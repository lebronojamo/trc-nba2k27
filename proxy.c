#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <wchar.h>
#include <string.h>
#include <stdio.h>
#include "telemetry.h"
#include "exports.generated.h"
static HMODULE self,system_version;
static INIT_ONCE init=INIT_ONCE_STATIC_INIT;
static FARPROC exports[17];
static volatile LONG loader_status; // 0 dormant; 1 booting; 2 no marker; 3 observing; 4 enabled; -1 load failure; -2 invalid marker; -3 build refused.
static wchar_t directory[MAX_PATH];
static void startup_note(const char *text){
 wchar_t path[MAX_PATH];if(wcslen(directory)+32>=MAX_PATH)return;
 wcscpy(path,directory);wcscat(path,L"TRC-loader-status.txt");
 HANDLE file=CreateFileW(path,FILE_APPEND_DATA,FILE_SHARE_READ,0,OPEN_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);
 if(file!=INVALID_HANDLE_VALUE){DWORD written;WriteFile(file,text,(DWORD)strlen(text),&written,0);CloseHandle(file);}
}
static uintptr_t missing_export(void) {SetLastError(ERROR_PROC_NOT_FOUND);return 0;}
static DWORD WINAPI boot(LPVOID retained) {
 wchar_t path[MAX_PATH];
 if(wcslen(directory)+32>=MAX_PATH){InterlockedExchange(&loader_status,-1);FreeLibraryAndExitThread(retained,0);}
 wcscpy(path,directory);wcscat(path,L"TRC-loader.mode");
 HANDLE input=CreateFileW(path,GENERIC_READ,FILE_SHARE_READ,0,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
 if(input==INVALID_HANDLE_VALUE){InterlockedExchange(&loader_status,2);FreeLibraryAndExitThread(retained,0);}
 char mode[64]={0};DWORD count=0;BOOL read_ok=ReadFile(input,mode,sizeof(mode)-1,&count,0);CloseHandle(input);
 int observe=read_ok && count==13 && !memcmp(mode,"TRC1\nOBSERVE\n",13);
 int automatic=read_ok && count==14 && !memcmp(mode,"TRC1\nAUTOSKIP\n",14);
 if(!observe && !automatic){InterlockedExchange(&loader_status,-2);FreeLibraryAndExitThread(retained,0);}
 startup_note(automatic?"Boot: AUTOSKIP requested.\r\n":"Boot: OBSERVE requested.\r\n");
 wcscpy(path,directory);wcscat(path,L"trc_presentation.dll");
 HMODULE plugin=LoadLibraryExW(path,0,LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR|LOAD_LIBRARY_SEARCH_SYSTEM32);
 if(!plugin){startup_note("Native DLL could not load.\r\n");InterlockedExchange(&loader_status,-1);FreeLibraryAndExitThread(retained,0);}
 int (*start)(void)=(void *)GetProcAddress(plugin,"TRC_Initialize");
 void (*enable)(int)=(void *)GetProcAddress(plugin,"TRC_SetEnabled");
 void (*observe_mode)(void)=(void *)GetProcAddress(plugin,"TRC_SetObserve");
 unsigned (*read_events)(TrcEvent *,unsigned)=(void *)GetProcAddress(plugin,"TRC_ReadEvents");
 LONG (*init_status)(void)=(void *)GetProcAddress(plugin,"TRC_InitStatus");
 void (*read_counters)(LONG64 *)=(void *)GetProcAddress(plugin,"TRC_GetCounters");
 if(!start || !enable || !observe_mode || !read_events || !init_status || !read_counters || start()!=1){
  char note[100];snprintf(note,sizeof(note),"Native initialization refused at stage %ld. No automatic skips enabled.\r\n",init_status?init_status():-1L);startup_note(note);
  InterlockedExchange(&loader_status,-3);FreeLibrary(plugin);FreeLibraryAndExitThread(retained,0);
 }
 startup_note("Native fingerprints matched; update observer attached.\r\n");
 if(automatic)enable(1);else observe_mode();InterlockedExchange(&loader_status,automatic?4:3);
 wcscpy(path,directory);wcscat(path,L"TRC-loader.log");
 HANDLE log=CreateFileW(path,GENERIC_WRITE,FILE_SHARE_READ,0,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);
 if(log!=INVALID_HANDLE_VALUE){const char *heading="tick,flow,state,flags,elapsed,minimum,maximum\r\n";DWORD written;WriteFile(log,heading,(DWORD)strlen(heading),&written,0);}
 wcscpy(path,directory);wcscat(path,L"TRC-loader-counters.csv");
 HANDLE counters=CreateFileW(path,GENERIC_WRITE,FILE_SHARE_READ,0,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);
 if(counters!=INVALID_HANDLE_VALUE){const char *heading="tick,updates,targets,requests,rejected\r\n";DWORD written;WriteFile(counters,heading,(DWORD)strlen(heading),&written,0);}
 ULONGLONG last_counter_tick=0;
 // Drain bounded telemetry off the game thread. No external companion process.
 for(;;){
  TrcEvent batch[32];unsigned count=read_events(batch,32);
  if(log!=INVALID_HANDLE_VALUE)for(unsigned i=0;i<count;i++){
   char line[180];int len=snprintf(line,sizeof(line),"%llu,%08x,%08x,%u,%.4f,%.4f,%.4f\r\n",(unsigned long long)batch[i].tick,batch[i].flow,batch[i].state,batch[i].flags,batch[i].elapsed,batch[i].minimum,batch[i].maximum);
   if(len>0 && len<(int)sizeof(line)){DWORD written;WriteFile(log,line,(DWORD)len,&written,0);}
  }
  ULONGLONG now=GetTickCount64();
  if(counters!=INVALID_HANDLE_VALUE && now-last_counter_tick>=5000){
   LONG64 values[4];read_counters(values);
   char line[160];int len=snprintf(line,sizeof(line),"%llu,%lld,%lld,%lld,%lld\r\n",(unsigned long long)now,(long long)values[0],(long long)values[1],(long long)values[2],(long long)values[3]);
   if(len>0 && len<(int)sizeof(line)){DWORD written;WriteFile(counters,line,(DWORD)len,&written,0);}
   last_counter_tick=now;
  }
  Sleep(250);
 }
 // Native component pins itself before touching the vtable. Retained until game exit.
 FreeLibraryAndExitThread(retained,0);
}
static BOOL CALLBACK initialize(PINIT_ONCE once,PVOID parameter,PVOID *context) {
 (void)once;(void)parameter;(void)context;
 wchar_t path[MAX_PATH];UINT n=GetSystemDirectoryW(path,MAX_PATH);
 if(!n || n+13>=MAX_PATH)return TRUE;
 wcscat(path,L"\\version.dll");
 system_version=LoadLibraryExW(path,0,LOAD_LIBRARY_SEARCH_SYSTEM32);
 if(system_version)for(unsigned i=0;i<17;i++)exports[i]=GetProcAddress(system_version,trc_version_exports[i]);
 DWORD count=GetModuleFileNameW(self,directory,MAX_PATH);
 if(!count || count>=MAX_PATH){InterlockedExchange(&loader_status,-1);return TRUE;}
 wchar_t *last=wcsrchr(directory,L'\\');if(!last){InterlockedExchange(&loader_status,-1);return TRUE;}last[1]=0;
 HMODULE retained=0;
 if(GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,(LPCWSTR)boot,&retained)){
  InterlockedExchange(&loader_status,1);HANDLE thread=CreateThread(0,0,boot,retained,0,0);
  if(thread)CloseHandle(thread);else{InterlockedExchange(&loader_status,-1);FreeLibrary(retained);}
 }
 return TRUE;
}
FARPROC trc_resolve(unsigned index) {
 DWORD error=GetLastError();InitOnceExecuteOnce(&init,initialize,0,0);SetLastError(error);
 return index<17 && exports[index]?exports[index]:(FARPROC)missing_export;
}
__declspec(dllexport) LONG TRC_LoaderStatus(void){return InterlockedCompareExchange(&loader_status,0,0);}
BOOL WINAPI DllMain(HINSTANCE module,DWORD reason,LPVOID reserved){
 (void)reserved;if(reason==DLL_PROCESS_ATTACH)self=module;return TRUE;
}
