#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"
static unsigned char module_data[0x60],root_data[0x1e0],state_data[0xd0],action_data[0x48];
static unsigned update_calls,done_calls,seen_skip,normal_requests,networked;
static unsigned char fake_online(void *p){(void)p;return (unsigned char)networked;}
static void fake_request(void *m,unsigned char whole){assert(m==module_data&&!whole);normal_requests++;}
static unsigned char fake_done(void *a,unsigned char skip){assert(a==action_data);done_calls++;seen_skip=skip;return 0;}
static void fake_update(void *m,float delta){
 assert(m==module_data&&delta==.016f);update_calls++;
 assert(action_done(action_data,0,0)==0); // Readiness remains owned by native action.
}
static void reset(void){
 memset(module_data,0,sizeof module_data);memset(root_data,0,sizeof root_data);memset(state_data,0,sizeof state_data);memset(action_data,0,sizeof action_data);
 image=(unsigned char *)(uintptr_t)0x140000000;
 *(void **)module_data=image+0x6cb6b18;*(void **)(module_data+0x10)=root_data;
 *(void **)root_data=image+0x6cb5ba8;root_data[0x10]=1;*(uint32_t *)(root_data+0x14)=0x38ee609e;
 *(void **)(root_data+0x1d8)=state_data;*(void **)state_data=image+0x6cb6638;
 *(uint32_t *)(state_data+0x40)=0xe276b56e;state_data[0xbc]=state_data[0xbd]=1;
 *(float *)(state_data+0xb0)=2;*(float *)(state_data+0xb4)=40;
 *(void **)(state_data+0x78)=action_data;*(void **)action_data=image+trc_action_methods[0].vtable;
 *(void **)(action_data+0x30)=state_data+0x48;
 original_update=fake_update;original_action_done[0]=fake_done;request_normal=fake_request;is_online=fake_online;
 update_calls=done_calls=seen_skip=normal_requests=networked=0;in_update=0;action_module=0;
 last_module=last_state_address=0;event_read=event_count=0;TRC_SetEnabled(1);
}
int main(void){
 unsigned cases=0;
 for(unsigned mode=0;mode<5;mode++){
  reset();
  if(mode==1)TRC_SetObserve();
  if(mode==2)networked=1;
  if(mode==3)*(uint32_t *)(root_data+0x14)=0x6c339c4b; // Actual FT flow is excluded.
  if(mode==4)*(void **)(module_data+0x18)=action_data; // Active transition blocks skip.
  update_hook(module_data,.016f);
  assert(update_calls==1&&done_calls==1&&seen_skip==(mode==0)&&normal_requests==(mode==0));
  assert(*(float *)(state_data+0xb0)==2&&*(float *)(state_data+0xb8)==0);
  // A later arbitrary zero minimum must not inherit the old update's lease.
  *(float *)(state_data+0xb0)=0;action_module=module_data;in_update=1;done_calls=0;
  assert(action_done(action_data,0,0)==0);assert(done_calls==1&&seen_skip==0);
  in_update=0;action_module=0;cases+=2;
 }
 printf("PASS %u scoped-minimum/action integration cases; native completion and timers preserved.\n",cases);
 return 0;
}
