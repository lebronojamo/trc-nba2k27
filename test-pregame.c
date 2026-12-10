#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"
static unsigned char module_bytes[0x60];
static uint32_t selected,foreign_output;
static unsigned calls,online_calls;
static int online,foreign_result;
static uint32_t *fake_select(void *module,uint32_t *out,unsigned kind){
 (void)kind;assert(module==module_bytes);calls++;
 *out=selected;return foreign_result?&foreign_output:out;
}
static unsigned char fake_online(void *unused){(void)unused;online_calls++;return (unsigned char)online;}
static void reset(uint32_t hash){
 memset(module_bytes,0,sizeof(module_bytes));image=(unsigned char *)(uintptr_t)0x140000000;
 *(void **)module_bytes=image+0x6cb7b18;selected=hash;
 calls=online_calls=0;online=foreign_result=0;event_read=event_count=0;
 original_select_flow=fake_select;is_online=fake_online;TRC_SetEnabled(1);
}
static void check(unsigned kind,uint32_t expected){
 unsigned char before[sizeof(module_bytes)];memcpy(before,module_bytes,sizeof(before));
 struct {uint32_t left,out,right;} output={0x11111111,0,0x22222222};
 uint32_t *r=select_flow_hook(module_bytes,&output.out,kind);
 assert(calls==1);assert(r==(foreign_result?&foreign_output:&output.out));
 assert(output.left==0x11111111 && output.right==0x22222222 && output.out==expected);
 assert(!memcmp(before,module_bytes,sizeof(before)));
 TrcEvent event;unsigned n=TRC_ReadEvents(&event,1);
 assert(n==(expected!=selected));
 if(n){assert(event.flow==selected && event.state==expected);assert(event.flags==8200);}
}
int main(void){
 unsigned cases=0;
 const uint32_t sources[]={0x0197dce6,0xf9676cd9,0xb0e90cd3,0x2e2c7fdf,0xdff5f21b,0xbb852a76,0x9691d63c,0x233c802f,0x165eaac1,0xc781c539,0xa10ebede,0x90b60056,0x27ec8897};
 for(unsigned i=0;i<sizeof(sources)/sizeof(sources[0]);i++){
  uint32_t source=sources[i];
  reset(source);check(0,0x8f8a6096);cases++;
  reset(source);TRC_SetObserve();check(0,source);assert(!online_calls);cases++;
  reset(source);TRC_SetEnabled(0);check(0,source);assert(!online_calls);cases++;
  reset(source);online=1;check(0,source);cases++;
  reset(source);*(void **)module_bytes=0;check(0,source);cases++;
  reset(source);*(void **)(module_bytes+0x10)=(void *)1;check(0,0x8f8a6096);cases++;
  reset(source);*(void **)(module_bytes+0x18)=(void *)1;check(0,0x8f8a6096);cases++;
  reset(source);module_bytes[0x5b]=1;check(0,0x8f8a6096);cases++;
  reset(source);foreign_result=1;check(0,source);cases++;
  for(unsigned kind=1;kind<=8;kind++){reset(source);check(kind,source);cases++;}
 }
 const uint32_t excluded[]={0,0x8f8a6096,0x950f4bf5,0x61704a80,0x4efc4c0e,0x6c339c4b,0x38ee609e,0x07dd4515,0x6e34ab2a,0xe5024d8b,0xffffffff};
 for(unsigned i=0;i<sizeof(excluded)/sizeof(excluded[0]);i++){reset(excluded[i]);check(0,excluded[i]);assert(!online_calls);cases++;}
 for(unsigned kind=1;kind<8;kind++){
  reset(0x950f4bf5u);check(kind,0x87ad08a0u);cases++;
  reset(0x950f4bf5u);online=1;check(kind,0x950f4bf5u);cases++;
  reset(0x950f4bf5u);TRC_SetObserve();check(kind,0x950f4bf5u);cases++;
  reset(0x950f4bf5u);TRC_SetEnabled(0);check(kind,0x950f4bf5u);cases++;
  reset(0x950f4bf5u);foreign_result=1;check(kind,0x950f4bf5u);cases++;
  reset(0x950f4bf5u);*(void **)module_bytes=0;check(kind,0x950f4bf5u);cases++;
  reset(0x61704a80u);check(kind,0x61704a80u);cases++;
  reset(0x87ad08a0u);check(kind,0x87ad08a0u);cases++;
 }
 reset(0x950f4bf5u);check(8,0x950f4bf5u);cases++;
 printf("PASS: %u pregame/halftime selector cases; native callback/return preserved, explicit offline roots only, no module writes, surrounding output intact. Synthetic only.\n",cases);
 return 0;
}
