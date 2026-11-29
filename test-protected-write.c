#ifdef NDEBUG
#undef NDEBUG
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <assert.h>
#include <stdio.h>
static unsigned calls,fail_mask;static LONG64 foreign_value;
static BOOL fake_protect(LPVOID p,SIZE_T n,DWORD protection,PDWORD old){
 calls++;if(fail_mask&(1u<<calls)){if(calls==2&&foreign_value)*(LONG64 *)p=foreign_value;SetLastError(ERROR_ACCESS_DENIED);return FALSE;}
 return VirtualProtect(p,n,protection,old);
}
#define VirtualProtect fake_protect
#include "protected-write.h"
#undef VirtualProtect
static DWORD protection_of(void *p){MEMORY_BASIC_INFORMATION m;assert(VirtualQuery(p,&m,sizeof(m)));return m.Protect;}
static void reset(LONG64 *p,unsigned failures,LONG64 foreign){DWORD ignored;assert(VirtualProtect(p,8,PAGE_READWRITE,&ignored));*p=10;assert(VirtualProtect(p,8,PAGE_READONLY,&ignored));calls=0;fail_mask=failures;foreign_value=foreign;trc_protection_fault=0;}
int main(void){
 LONG64 *p=VirtualAlloc(0,4096,MEM_COMMIT|MEM_RESERVE,PAGE_READWRITE);assert(p);
 reset(p,0,0);assert(trc_exchange_u64(p,10,20));assert(*p==20&&protection_of(p)==PAGE_READONLY&&!trc_protection_fault);
 reset(p,0,0);assert(!trc_exchange_u64(p,11,20));assert(*p==10&&protection_of(p)==PAGE_READONLY&&!trc_protection_fault);
 reset(p,1u<<1,0);assert(!trc_exchange_u64(p,10,20));assert(*p==10&&protection_of(p)==PAGE_READONLY&&calls==1);
 reset(p,1u<<2,0);assert(!trc_exchange_u64(p,10,20));assert(*p==10&&protection_of(p)==PAGE_READONLY&&trc_protection_fault==1&&calls==3);
 reset(p,(1u<<2)|(1u<<3),0);assert(!trc_exchange_u64(p,10,20));assert(*p==10&&trc_protection_fault==2&&calls==3);
 reset(p,1u<<2,30);assert(!trc_exchange_u64(p,10,20));assert(*p==30&&protection_of(p)==PAGE_READONLY&&trc_protection_fault==1);
 reset(p,0,0);assert(!trc_exchange_u64((LONG64 *)((char *)p+1),10,20));assert(!calls&&*p==10);
 VirtualFree(p,0,MEM_RELEASE);puts("PASS: 7 protected-write cases, including injected restore failures, rollback, foreign edits and alignment rejection. Offline only.");return 0;
}
