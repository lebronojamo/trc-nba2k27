#ifdef NDEBUG
#undef NDEBUG
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <assert.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include "exports.generated.h"
int main(int argc,char **argv){
 HMODULE proxy=LoadLibraryW(L"build/version.dll");assert(proxy);
 WCHAR system_path[MAX_PATH];GetSystemDirectoryW(system_path,MAX_PATH);wcscat(system_path,L"\\version.dll");
 HMODULE system=LoadLibraryExW(system_path,0,LOAD_LIBRARY_SEARCH_SYSTEM32);assert(system && system!=proxy);
 for(unsigned i=0;i<17;i++)assert(GetProcAddress(proxy,trc_version_exports[i]));
 LONG (*status)(void)=(void *)GetProcAddress(proxy,"TRC_LoaderStatus");assert(status && status()==0);
 DWORD (WINAPI *size_proxy)(LPCWSTR,LPDWORD)=(void *)GetProcAddress(proxy,"GetFileVersionInfoSizeW");
 DWORD (WINAPI *size_system)(LPCWSTR,LPDWORD)=(void *)GetProcAddress(system,"GetFileVersionInfoSizeW");
 WCHAR filename[MAX_PATH];GetSystemDirectoryW(filename,MAX_PATH);wcscat(filename,L"\\kernel32.dll");
 DWORD p_handle=0,s_handle=0,p_size=size_proxy(filename,&p_handle),s_size=size_system(filename,&s_handle);assert(p_size && p_size==s_size && p_handle==s_handle);
 BOOL (WINAPI *get_proxy)(LPCWSTR,DWORD,DWORD,LPVOID)=(void *)GetProcAddress(proxy,"GetFileVersionInfoW");
 BOOL (WINAPI *get_system)(LPCWSTR,DWORD,DWORD,LPVOID)=(void *)GetProcAddress(system,"GetFileVersionInfoW");
 void *p=calloc(1,p_size),*s=calloc(1,s_size);assert(p && s);assert(get_proxy(filename,0,p_size,p));assert(get_system(filename,0,s_size,s));assert(!memcmp(p,s,p_size));
 BOOL (WINAPI *query)(LPCVOID,LPCWSTR,LPVOID*,PUINT)=(void *)GetProcAddress(proxy,"VerQueryValueW");
 void *value=0;UINT length=0;assert(query(p,L"\\",&value,&length));assert(length>=sizeof(VS_FIXEDFILEINFO));assert(((VS_FIXEDFILEINFO *)value)->dwSignature==VS_FFI_SIGNATURE);
 // Five arguments exercises the first stack argument after the thunk restores the caller's stack.
 BOOL (WINAPI *get_ex)(DWORD,LPCWSTR,DWORD,DWORD,LPVOID)=(void *)GetProcAddress(proxy,"GetFileVersionInfoExW");
 assert(get_ex(FILE_VER_GET_LOCALISED,filename,0,p_size,p));
 DWORD (WINAPI *find_proxy)(DWORD,LPCWSTR,LPCWSTR,LPCWSTR,LPWSTR,PUINT,LPWSTR,PUINT)=(void *)GetProcAddress(proxy,"VerFindFileW");
 DWORD (WINAPI *find_system)(DWORD,LPCWSTR,LPCWSTR,LPCWSTR,LPWSTR,PUINT,LPWSTR,PUINT)=(void *)GetProcAddress(system,"VerFindFileW");
 WCHAR pc[MAX_PATH]={0},pd[MAX_PATH]={0},sc[MAX_PATH]={0},sd[MAX_PATH]={0},windir[MAX_PATH];GetWindowsDirectoryW(windir,MAX_PATH);
 UINT pcl=MAX_PATH,pdl=MAX_PATH,scl=MAX_PATH,sdl=MAX_PATH;
 DWORD pr=find_proxy(0,L"kernel32.dll",windir,windir,pc,&pcl,pd,&pdl);
 DWORD sr=find_system(0,L"kernel32.dll",windir,windir,sc,&scl,sd,&sdl);
 assert(pr==sr && pcl==scl && pdl==sdl && !wcscmp(pc,sc) && !wcscmp(pd,sd));
 for(unsigned i=0;i<200 && status()==1;i++)Sleep(10);
 LONG expected=argc>1?atoi(argv[1]):2;
 assert(status()==expected); // Exact marker, loading and non-game refusal paths are distinguished.
 free(p);free(s);FreeLibrary(proxy);FreeLibrary(system);
 puts("PASS: all 17 version exports; real system data parity; stack-argument forwarding; non-game activation refused. No game launched.");return 0;
}
