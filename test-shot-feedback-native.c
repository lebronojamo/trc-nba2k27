#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"

static unsigned networked,online_calls,checks;
static unsigned char fake_online(void *p){(void)p;online_calls++;return (unsigned char)networked;}
static unsigned char *settings,*other;
static const SIZE_T extent=0x5000;
static void check(int condition){assert(condition);checks++;}
static void fixture(unsigned char *p){
 memset(p,0x5a,extent);p[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=0;
 for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
  uint32_t v=i%5u;memcpy(p+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,&v,4);
  p[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=0;
  p[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=0;
 }
}
static void assert_forced(unsigned char *p){
 check(p[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]==1);
 for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
  uint32_t v;memcpy(&v,p+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,4);
  check(v==4 && p[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]==1 &&
        p[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]==1);
 }
}
static void reset(void){
 fixture(settings);fixture(other);networked=online_calls=0;
 memset(&shot_feedback_settings,0,sizeof shot_feedback_settings);trc_protection_fault=0;
 *(unsigned char **)(image+0xab83850)=settings;is_online=fake_online;TRC_SetEnabled(0);
}
int main(void){
 image=VirtualAlloc(0,TRC_IMAGE_SIZE,MEM_RESERVE,PAGE_NOACCESS);assert(image);
 assert(VirtualAlloc(image+0xab83000,0x1000,MEM_COMMIT,PAGE_READWRITE));
 settings=VirtualAlloc(0,extent,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(settings);
 other=VirtualAlloc(0,extent,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(other);
 unsigned char before[0x5000];DWORD old;
 reset();memcpy(before,settings,extent);update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !online_calls && !shot_feedback_settings.owner);
 reset();memcpy(before,settings,extent);TRC_SetObserve();update_shot_feedback_settings();
 assert_forced(settings);check(online_calls==1 && shot_feedback_settings.owner==settings);
 TRC_SetEnabled(0);update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !shot_feedback_settings.owner && online_calls==1);
 reset();memcpy(before,settings,extent);TRC_SetEnabled(1);update_shot_feedback_settings();assert_forced(settings);
 networked=1;update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !shot_feedback_settings.owner && online_calls==2);
 reset();networked=1;TRC_SetEnabled(1);memcpy(before,settings,extent);update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !shot_feedback_settings.owner && online_calls==1);
 reset();TRC_SetEnabled(1);memcpy(before,settings,extent);
 assert(VirtualProtect(settings,extent,PAGE_READONLY,&old));update_shot_feedback_settings();
 check(!shot_feedback_settings.owner && !memcmp(before,settings,extent) && !online_calls);
 assert(VirtualProtect(settings,extent,PAGE_READWRITE,&old));
 // The complete extent must be writable, including separate later regions.
 reset();TRC_SetEnabled(1);memcpy(before,settings,extent);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READONLY,&old));update_shot_feedback_settings();
 check(!shot_feedback_settings.owner && !memcmp(before,settings,extent) && !online_calls);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE,&old));
 reset();TRC_SetEnabled(1);assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE|PAGE_GUARD,&old));
 update_shot_feedback_settings();check(!shot_feedback_settings.owner && !online_calls);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE,&old));
 // An already owned buffer becoming guarded is forgotten without writes.
 reset();TRC_SetEnabled(1);update_shot_feedback_settings();memcpy(before,settings,extent);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE|PAGE_GUARD,&old));
 update_shot_feedback_settings();check(!shot_feedback_settings.owner);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE,&old));
 check(!memcmp(before,settings,extent));
 reset();TRC_SetEnabled(1);assert(VirtualProtect(settings+0x4000,0x1000,PAGE_NOACCESS,&old));
 update_shot_feedback_settings();check(!shot_feedback_settings.owner && !online_calls);
 assert(VirtualProtect(settings+0x4000,0x1000,PAGE_READWRITE,&old));
 reset();TRC_SetEnabled(1);update_shot_feedback_settings();
 // The old owner may already be inaccessible before GameData is replaced.
 assert(VirtualProtect(settings,extent,PAGE_NOACCESS,&old));
 *(unsigned char **)(image+0xab83850)=other;memcpy(before,other,extent);update_shot_feedback_settings();
 assert_forced(other);check(shot_feedback_settings.owner==other);
 TRC_SetEnabled(0);update_shot_feedback_settings();check(!memcmp(before,other,extent));
 assert(VirtualProtect(settings,extent,PAGE_READWRITE,&old));
 reset();TRC_SetEnabled(1);update_shot_feedback_settings();
 assert(VirtualProtect(settings,extent,PAGE_READONLY,&old));update_shot_feedback_settings();
 check(!shot_feedback_settings.owner);assert(VirtualProtect(settings,extent,PAGE_READWRITE,&old));
 reset();shot_feedback_settings.owner=(unsigned char *)1;*(unsigned char **)(image+0xab83850)=0;
 update_shot_feedback_settings();check(!shot_feedback_settings.owner);
 reset();TRC_SetEnabled(1);
 // A malformed final slot cannot cause earlier slots to be partly changed.
 uint32_t invalid=5;memcpy(settings+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+15u*TRC_SHOT_FEEDBACK_STRIDE,&invalid,4);
 memcpy(before,settings,extent);update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !shot_feedback_settings.owner);
 reset();TRC_SetEnabled(1);memcpy(before,settings,extent);
 assert(VirtualProtect(image+0xab83000,0x1000,PAGE_NOACCESS,&old));update_shot_feedback_settings();
 check(!memcmp(before,settings,extent) && !online_calls);assert(VirtualProtect(image+0xab83000,0x1000,PAGE_READWRITE,&old));
 check(writable_settings(settings,TRC_SHOT_FEEDBACK_REQUIRED_SIZE));
 check(!writable_settings(0,TRC_SHOT_FEEDBACK_REQUIRED_SIZE));
 check(!writable_settings((void *)(UINTPTR_MAX-8u),16));
 unsigned char *reserved=VirtualAlloc(0,extent,MEM_RESERVE,PAGE_NOACCESS);assert(reserved);
 check(!writable_settings(reserved,TRC_SHOT_FEEDBACK_REQUIRED_SIZE));
 assert(VirtualFree(reserved,0,MEM_RELEASE));assert(VirtualFree(other,0,MEM_RELEASE));
 assert(VirtualFree(settings,0,MEM_RELEASE));assert(VirtualFree(image,0,MEM_RELEASE));
 printf("PASS: %u HUD-wrapper guard checks, scoreboard-only/autoskip activation, disable/online restore, read-only and split-region/guard/noaccess refusal, replacement/null owners, unreadable pointer slot and overflow/uncommitted rejection. Synthetic host only.\n",checks);
 return 0;
}
