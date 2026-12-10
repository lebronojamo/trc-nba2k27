#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"
static unsigned char module_bytes[0x60],root_bytes[0x1e0],state_bytes[0xd0],action_bytes[0x48],foreign_bytes[0x48];
static unsigned calls,last_skip;
static int networked;
static unsigned char result;
static unsigned char fake_online(void *p){(void)p;return (unsigned char)networked;}
static unsigned char fake_done(void *a,unsigned char skip){assert(a==action_bytes);calls++;last_skip=skip;return result;}
static void reset(unsigned kind){
 memset(module_bytes,0,sizeof(module_bytes));memset(root_bytes,0,sizeof(root_bytes));memset(state_bytes,0,sizeof(state_bytes));memset(action_bytes,0,sizeof(action_bytes));
 image=(unsigned char *)(uintptr_t)0x140000000;
 *(void **)(module_bytes+0x10)=root_bytes;*(void **)root_bytes=image+0x6cb6ba8;root_bytes[0x10]=1;
 *(void **)(root_bytes+0x1d8)=state_bytes;*(void **)state_bytes=image+0x6cb7638;state_bytes[0xbc]=1;
 const TrcActionRule *r=0;
 for(size_t i=0;i<sizeof(trc_action_rules)/sizeof(trc_action_rules[0]);i++)if(trc_action_rules[i].kind==kind){r=&trc_action_rules[i];break;}
 assert(r);*(uint32_t *)(root_bytes+0x14)=r->flow;*(uint32_t *)(state_bytes+0x40)=r->state;
 *(float *)(state_bytes+0xb0)=r->minimum;*(float *)(state_bytes+0xb8)=r->minimum;*(float *)(state_bytes+0xb4)=120;
 *(void **)(state_bytes+0x78)=action_bytes;*(void **)action_bytes=image+trc_action_methods[kind].vtable;*(void **)(action_bytes+0x30)=state_bytes+0x48;
 action_module=module_bytes;in_update=1;is_online=fake_online;original_action_done[kind]=fake_done;
 action_log_state=0;action_log_mask=0;event_read=event_count=0;calls=last_skip=0;networked=0;result=0;TRC_SetEnabled(1);
}
static void check(unsigned kind,unsigned char incoming,unsigned char expected){
 unsigned char before[sizeof(module_bytes)+sizeof(root_bytes)+sizeof(state_bytes)+sizeof(action_bytes)];
 memcpy(before,module_bytes,sizeof(module_bytes));memcpy(before+sizeof(module_bytes),root_bytes,sizeof(root_bytes));memcpy(before+sizeof(module_bytes)+sizeof(root_bytes),state_bytes,sizeof(state_bytes));memcpy(before+sizeof(module_bytes)+sizeof(root_bytes)+sizeof(state_bytes),action_bytes,sizeof(action_bytes));
 assert(action_done(action_bytes,incoming,kind)==result);assert(calls==1);assert(last_skip==expected);
 assert(!memcmp(before,module_bytes,sizeof(module_bytes)));assert(!memcmp(before+sizeof(module_bytes),root_bytes,sizeof(root_bytes)));assert(!memcmp(before+sizeof(module_bytes)+sizeof(root_bytes),state_bytes,sizeof(state_bytes)));assert(!memcmp(before+sizeof(module_bytes)+sizeof(root_bytes)+sizeof(state_bytes),action_bytes,sizeof(action_bytes)));
}
int main(void){
 for(unsigned kind=0;kind<TRC_ACTION_COUNT;kind++){
  reset(kind);check(kind,0,1); // Native false is preserved: wrapper never forces completion.
  reset(kind);TRC_SetObserve();check(kind,0,0);
  reset(kind);TRC_SetEnabled(0);check(kind,0,0);
  reset(kind);in_update=0;check(kind,0,0);
  reset(kind);action_module=0;check(kind,0,0);
  reset(kind);networked=1;check(kind,0,0);
  reset(kind);*(void **)(module_bytes+0x18)=action_bytes;check(kind,0,0);
  reset(kind);module_bytes[0x5b]=1;check(kind,0,0);
  reset(kind);state_bytes[0xbc]=0;check(kind,0,0);
  reset(kind);*(float *)(state_bytes+0xb8)=-1;check(kind,0,0);
  reset(kind);*(float *)(state_bytes+0xb8)=NAN;check(kind,0,0);
  reset(kind);*(float *)(state_bytes+0xb0)+=1;check(kind,0,0);
  reset(kind);*(uint32_t *)(state_bytes+0x40)=0;check(kind,0,0);
  reset(kind);*(void **)action_bytes=0;check(kind,0,0);
  reset(kind);*(void **)(state_bytes+0x78)=state_bytes+0x48;check(kind,0,0);
  reset(kind);*(void **)(state_bytes+0x78)=(void *)1;check(kind,0,0);
  reset(kind);memset(foreign_bytes,0,sizeof(foreign_bytes));*(void **)(foreign_bytes+0x30)=foreign_bytes;*(void **)(state_bytes+0x78)=foreign_bytes;check(kind,0,0);
  reset(kind);in_update=0;networked=1;result=1;check(kind,1,1); // Existing native/user skip stays intact.
 }
 // Atomic slot replacement must preserve a foreign pointer and page protection.
 void **cell=VirtualAlloc(0,4096,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(cell);*cell=(void *)1;
 DWORD old;assert(VirtualProtect(cell,4096,PAGE_READONLY,&old));
 assert(!replace_slot(cell,(void *)2,(void *)3));assert(*cell==(void *)1);
 assert(replace_slot(cell,(void *)1,(void *)3));assert(*cell==(void *)3);
 MEMORY_BASIC_INFORMATION info;assert(VirtualQuery(cell,&info,sizeof(info)));assert(info.Protect==PAGE_READONLY);
 assert(replace_slot(cell,(void *)3,(void *)1));VirtualFree(cell,0,MEM_RELEASE);
 printf("PASS: %u presentation-action guard cases; native return preserved, no state/timer writes, foreign/cyclic actions rejected; atomic slot/protection checks. Synthetic only.\n",18*TRC_ACTION_COUNT);
 return 0;
}
