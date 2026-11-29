#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>
int WINAPI wWinMain(HINSTANCE instance,HINSTANCE previous,PWSTR args,int show){
 (void)instance;(void)previous;(void)args;(void)show;
 wchar_t directory[MAX_PATH],runtime[MAX_PATH],script[MAX_PATH],command[3*MAX_PATH+128];
 DWORD n=GetModuleFileNameW(0,directory,MAX_PATH);if(!n || n>=MAX_PATH)return 1;
 wchar_t *end=wcsrchr(directory,L'\\');if(!end)return 1;end[1]=0;
 if(wcslen(directory)+48>=MAX_PATH)return 1;
 wcscpy(runtime,directory);wcscat(runtime,L"runtime\\pwsh.exe");
 wcscpy(script,directory);wcscat(script,L"manager-start.ps1");
 if(GetFileAttributesW(runtime)==INVALID_FILE_ATTRIBUTES || GetFileAttributesW(script)==INVALID_FILE_ATTRIBUTES){MessageBoxW(0,L"Keep TRC Manager.exe with its runtime, scripts and bundle folders.",L"TRC Manager",MB_OK|MB_ICONERROR);return 1;}
 swprintf(command,sizeof(command)/sizeof(command[0]),L"\"%ls\" -NoLogo -NoProfile -STA -File \"%ls\"",runtime,script);
 STARTUPINFOW startup={.cb=sizeof(startup)};PROCESS_INFORMATION process={0};
 if(!CreateProcessW(runtime,command,0,0,FALSE,CREATE_NO_WINDOW,0,directory,&startup,&process)){MessageBoxW(0,L"The TRC interface could not start. No game files were changed.",L"TRC Manager",MB_OK|MB_ICONERROR);return 1;}
 CloseHandle(process.hThread);CloseHandle(process.hProcess);return 0;
}
