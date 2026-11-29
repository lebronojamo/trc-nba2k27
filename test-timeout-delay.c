#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"
static unsigned char m[0x60],r[0x1e0],next_state[0xd0];
static unsigned char *s;
static int scenario,networked,want_zero,originals,requests;
static float expected_min;
static unsigned char offline(void *unused){(void)unused;return (unsigned char)networked;}
static void request(void *module,unsigned char whole){assert(module==m && whole==0);m[0x58]=1;requests++;}
static void original(void *module,float delta){
 assert(module==m && delta==0.016f);originals++;
 assert(*(float *)(s+0xb0)==(want_zero?0:expected_min));
 assert(*(float *)(s+0xb8)==0); // No invented elapsed time.
 if(scenario==4){
  // Native cf3cc0 consumes the per-frame request before testing readiness.
  // An early request must not prevent retries while the native action waits.
  assert(m[0x58]==1);m[0x58]=0;
  if(originals==5){*(void **)(m+0x10)=0;assert(VirtualFree(s,0,MEM_RELEASE));}
  return;
 }
 if(scenario==1){
  *(void **)(m+0x10)=0;
  assert(VirtualFree(s,0,MEM_RELEASE)); // ExitFlow lifetime: must not touch freed state.
 }else if(scenario==2)*(float *)(s+0xb0)=9; // Preserve a native/foreign update.
 else if(scenario==3)*(void **)(r+0x1d8)=next_state; // Root retains previous state.
}
static void reset(unsigned second){
 memset(m,0,sizeof(m));memset(r,0,sizeof(r));
 s=VirtualAlloc(0,4096,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(s);
 image=(unsigned char *)(uintptr_t)0x140000000;
 *(void **)(m+0x10)=r;*(void **)r=image+0x6cb5ba8;r[0x10]=1;
 *(uint32_t *)(r+0x14)=0x4efc4c0e;*(void **)(r+0x1d8)=s;
 *(void **)s=image+0x6cb6638;*(uint32_t *)(s+0x40)=second==1?0x707b61e7:second==2?0x5d566517:0xc58699f5;
 expected_min=second==1?1:3;*(float *)(s+0xb0)=expected_min;*(float *)(s+0xb4)=second==1?90:25;
 s[0xbc]=s[0xbd]=1;
 original_update=original;request_normal=request;is_online=offline;
 scenario=networked=originals=requests=in_update=0;want_zero=1;
 last_module=last_state_address=0;last_flow=last_state=requested_flow=requested_state=0;
 event_read=event_count=0;TRC_SetEnabled(1);
}
static void run(void){
 update_hook(m,0.016f);assert(originals==1);assert(requests==want_zero);
 if(scenario!=1){assert(*(float *)(s+0xb0)==(scenario==2?9:expected_min));assert(*(float *)(s+0xb8)==0);assert(VirtualFree(s,0,MEM_RELEASE));}
}
int main(void){
 unsigned cases=0;
 for(unsigned second=0;second<3;second++){
  reset(second);run();cases++;
  reset(second);scenario=1;run();cases++;
  reset(second);scenario=2;run();cases++;
  reset(second);scenario=3;run();cases++;
  reset(second);networked=1;want_zero=0;run();cases++;
  reset(second);TRC_SetObserve();want_zero=0;run();cases++;
  reset(second);TRC_SetEnabled(0);want_zero=0;run();cases++;
  reset(second);m[0x5b]=1;want_zero=0;run();cases++;
  reset(second);*(void **)(m+0x18)=next_state;want_zero=0;run();cases++;
  reset(second);s[0xbc]=0;want_zero=0;run();cases++;
  reset(second);s[0xbd]=0;want_zero=0;run();cases++;
  reset(second);*(float *)(s+0xb4)+=1;want_zero=0;run();cases++;
  reset(second);*(uint32_t *)(s+0x40)=0;want_zero=0;run();cases++;
  reset(second);scenario=4;
  for(unsigned frame=1;frame<=5;frame++){
   update_hook(m,0.016f);assert(originals==(int)frame&&requests==(int)frame);
   if(frame<5){assert(*(void **)(m+0x10)==r);assert(*(float *)(s+0xb0)==expected_min);}
  }
  assert(*(void **)(m+0x10)==0);cases++;
 }
 // Exercise the same lifetime protection against two independent break roots.
 const struct {uint32_t flow,state;float min,max;} breaks[]={
  {0x61704a80u,0x86dbf7c5u,5,120},{0x38ee609eu,0xe276b56eu,2,40}
 };
 for(size_t i=0;i<sizeof(breaks)/sizeof(breaks[0]);i++){
  for(int variant=0;variant<9;variant++){
   reset(0);
   *(uint32_t *)(r+0x14)=breaks[i].flow;
   *(uint32_t *)(s+0x40)=breaks[i].state;
   expected_min=breaks[i].min;*(float *)(s+0xb0)=expected_min;
   *(float *)(s+0xb4)=breaks[i].max;
   if(variant<4)scenario=variant;
   if(variant==4){networked=1;want_zero=0;}
   if(variant==5){TRC_SetObserve();want_zero=0;}
   if(variant==6){*(uint32_t *)(r+0x14)=0x6c339c4bu;want_zero=0;}
   if(variant==7){*(uint32_t *)(s+0x40)=0x87b68a4bu;want_zero=0;}
   if(variant==8){*(float *)(s+0xb4)+=1;want_zero=0;}
   run();cases++;
  }
 }
 printf("PASS: %u timeout-delay scope, native lifetime, restore and rejection cases. Gameplay clocks untouched; synthetic host only.\n",cases);
 return 0;
}
