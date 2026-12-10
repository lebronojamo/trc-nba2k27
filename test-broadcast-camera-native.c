#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"

static unsigned checks,ready_calls,id_calls,context_calls,valid_calls,set_calls,online_calls;
static unsigned char *owner,*replacement;
static int32_t selected,context_id,expected_target;
static int native_ready,networked,keep_current;
static unsigned char valid_ids[64];
static void check_at(int condition,unsigned line){
 if(!condition)fprintf(stderr,"FAIL: native Broadcast check at line %u (check %u)\n",line,checks+1);
 assert(condition);checks++;
}
#define check(condition) check_at((condition),__LINE__)
static unsigned camera_calls(void){return ready_calls+id_calls+context_calls+valid_calls+set_calls;}
static int32_t fake_id(void){id_calls++;return selected;}
static int32_t fake_context(void){context_calls++;return context_id;}
static unsigned char fake_ready(void){ready_calls++;return (unsigned char)native_ready;}
static unsigned char fake_valid(int32_t id){
 valid_calls++;check(id>=0);
 return (unsigned char)(id<(int32_t)sizeof(valid_ids) && valid_ids[id]);
}
static unsigned char fake_online(void *p){check(!p);online_calls++;return (unsigned char)networked;}
static void fake_set(int32_t target,unsigned char rebuild,unsigned char cut,unsigned char flag,
 const void *file,uint32_t line){
 check(target==expected_target);check(rebuild==1);check(cut==1);check(flag==0);
 check(file==image+TRC_CAMERA_MENU_FILE_RVA);check(line==487 && line==TRC_CAMERA_MENU_LINE);
 set_calls++;if(!keep_current)selected=target;
}
static void clear_counts(void){ready_calls=id_calls=context_calls=valid_calls=set_calls=online_calls=0;}
static void callbacks(void){
 camera_active_id=fake_id;camera_context=fake_context;camera_ready=fake_ready;
 camera_valid=fake_valid;camera_set_active=fake_set;is_online=fake_online;
}
static void reset(void){
 memset(&broadcast_camera,0,sizeof(broadcast_camera));
 image[TRC_CAMERA_INITIALIZED_RVA]=1;image[TRC_CAMERA_OVERRIDE_RVA]=0;
 *(unsigned char **)(image+0xab83850)=owner;
 memset(owner,0x5a,4096);memset(replacement,0xa5,4096);memset(valid_ids,1,sizeof(valid_ids));
 selected=2;context_id=17;expected_target=8;native_ready=1;networked=keep_current=0;
 callbacks();
 trc_protection_fault=0;TRC_SetEnabled(1);clear_counts();
}
static void empty(void){check(!broadcast_camera.owner && !broadcast_camera.context && !broadcast_camera.previous_id);}
static void restored(unsigned expected_calls,int32_t target,const void *expected_owner){
 check(set_calls==expected_calls && selected==target);
 check(broadcast_camera.owner==expected_owner && broadcast_camera.previous_id==target &&
       broadcast_camera.context==(uintptr_t)(uint32_t)context_id);
 update_broadcast_camera();check(set_calls==expected_calls && selected==target);empty();
}
static void denied(unsigned expected_online_calls){
 clear_counts();update_broadcast_camera();check(!camera_calls() && online_calls==expected_online_calls);empty();
}
static void waiting(unsigned expected_ready_calls,unsigned expected_online_calls){
 clear_counts();update_broadcast_camera();
 check(ready_calls==expected_ready_calls && !id_calls && !context_calls && !valid_calls && !set_calls);
 check(online_calls==expected_online_calls);
 check(broadcast_camera.owner==owner && broadcast_camera.context==17 && broadcast_camera.previous_id==2);
 check(selected==8);
}
int main(void){
 image=VirtualAlloc(0,TRC_IMAGE_SIZE,MEM_RESERVE,PAGE_NOACCESS);assert(image);
 assert(VirtualAlloc(image+0xab83000,4096,MEM_COMMIT,PAGE_READWRITE));
 assert(VirtualAlloc(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,MEM_COMMIT,PAGE_READWRITE));
 owner=VirtualAlloc(0,4096,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(owner);
 replacement=VirtualAlloc(0,4096,MEM_RESERVE|MEM_COMMIT,PAGE_READWRITE);assert(replacement);
 unsigned char before[4096];DWORD old;
 check(TRC_CAMERA_INITIALIZED_RVA==0xa6a87b0u && TRC_CAMERA_OVERRIDE_RVA==0xa6a87bcu);
 for(unsigned mode=1;mode<=2;mode++){
  reset();if(mode==1)TRC_SetObserve();memcpy(before,owner,sizeof(before));
  update_broadcast_camera();check(set_calls==1 && selected==8);
  check(broadcast_camera.owner==owner && broadcast_camera.context==17 && broadcast_camera.previous_id==2);
  check(!memcmp(before,owner,sizeof(before)) && image[TRC_CAMERA_INITIALIZED_RVA]==1 && !image[TRC_CAMERA_OVERRIDE_RVA]);
  update_broadcast_camera();update_broadcast_camera();check(set_calls==1 && broadcast_camera.previous_id==2);
  expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();restored(2,2,owner);
  update_broadcast_camera();check(set_calls==2);empty();
 }
 reset();TRC_SetEnabled(0);update_broadcast_camera();check(!set_calls && online_calls==1 && selected==2);empty();
 reset();networked=1;image[TRC_CAMERA_INITIALIZED_RVA]=0;update_broadcast_camera();
 check(!camera_calls() && online_calls==1 && selected==2);empty();
 reset();update_broadcast_camera();networked=1;clear_counts();update_broadcast_camera();
 check(!camera_calls() && online_calls==1 && selected==8);empty();
 // The online gate precedes even unavailable pointer/initialization guards.
 reset();update_broadcast_camera();networked=1;
 assert(VirtualProtect(image+0xab83000,4096,PAGE_NOACCESS,&old));
 clear_counts();update_broadcast_camera();check(!camera_calls() && online_calls==1);empty();
 assert(VirtualProtect(image+0xab83000,4096,PAGE_READWRITE,&old));
 reset();selected=8;update_broadcast_camera();update_broadcast_camera();check(!set_calls && broadcast_camera.previous_id==8);
 TRC_SetEnabled(0);update_broadcast_camera();check(!set_calls);empty();

 // Temporary guard failures keep the first snapshot without camera API calls.
 for(unsigned missing=0;missing<5;missing++){
  reset();update_broadcast_camera();
  if(missing==0)camera_active_id=0;
  if(missing==1)camera_context=0;
  if(missing==2)camera_ready=0;
  if(missing==3)camera_valid=0;
  if(missing==4)camera_set_active=0;
  waiting(0,0);
  callbacks();expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();
  restored(1,2,owner);
 }
 reset();update_broadcast_camera();image[TRC_CAMERA_INITIALIZED_RVA]=0;waiting(0,1);
 image[TRC_CAMERA_INITIALIZED_RVA]=1;expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();
 restored(1,2,owner);
 reset();image[TRC_CAMERA_INITIALIZED_RVA]=2;denied(1);
 reset();update_broadcast_camera();image[TRC_CAMERA_OVERRIDE_RVA]=1;waiting(0,1);
 image[TRC_CAMERA_OVERRIDE_RVA]=0;expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();
 restored(1,2,owner);
 reset();assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_NOACCESS,&old));denied(1);
 assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_READWRITE,&old));
 reset();assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_READWRITE|PAGE_GUARD,&old));denied(1);
 assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_READWRITE,&old));
 reset();update_broadcast_camera();assert(VirtualProtect(image+0xab83000,4096,PAGE_NOACCESS,&old));waiting(0,1);
 assert(VirtualProtect(image+0xab83000,4096,PAGE_READWRITE,&old));
 expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();restored(1,2,owner);
 reset();update_broadcast_camera();*(unsigned char **)(image+0xab83850)=0;denied(1);
 reset();*(unsigned char **)(image+0xab83850)=(void *)(uintptr_t)1;denied(1);
 reset();update_broadcast_camera();assert(VirtualProtect(owner,4096,PAGE_NOACCESS,&old));waiting(0,1);
 assert(VirtualProtect(owner,4096,PAGE_READWRITE,&old));
 expected_target=2;TRC_SetEnabled(0);update_broadcast_camera();restored(1,2,owner);
 reset();native_ready=0;update_broadcast_camera();
 check(ready_calls==1 && !id_calls && !context_calls && !valid_calls && !set_calls && online_calls==1);empty();
 reset();update_broadcast_camera();native_ready=0;waiting(1,1);
 native_ready=1;expected_target=2;TRC_SetEnabled(0);clear_counts();update_broadcast_camera();
 restored(1,2,owner);
 // Context changes can be proved safely only after native readiness returns.
 reset();update_broadcast_camera();image[TRC_CAMERA_INITIALIZED_RVA]=0;context_id=18;waiting(0,1);
 image[TRC_CAMERA_INITIALIZED_RVA]=1;TRC_SetEnabled(0);clear_counts();update_broadcast_camera();
 check(!set_calls && selected==8);empty();

 // These globals and the owner are read-only inputs, not direct patch targets.
 reset();memcpy(before,owner,sizeof(before));
 assert(VirtualProtect(owner,4096,PAGE_READONLY,&old));
 assert(VirtualProtect(image+0xab83000,4096,PAGE_READONLY,&old));
 assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_READONLY,&old));
 update_broadcast_camera();check(set_calls==1 && selected==8 && !memcmp(before,owner,sizeof(before)));
 assert(VirtualProtect(owner,4096,PAGE_READWRITE,&old));
 assert(VirtualProtect(image+0xab83000,4096,PAGE_READWRITE,&old));
 assert(VirtualProtect(image+(TRC_CAMERA_INITIALIZED_RVA&~0xfffu),4096,PAGE_READWRITE,&old));

 reset();valid_ids[8]=0;update_broadcast_camera();check(!set_calls && selected==2);empty();
 reset();valid_ids[2]=0;update_broadcast_camera();check(!set_calls && selected==2);empty();
 reset();selected=-1;update_broadcast_camera();check(!set_calls && selected==-1);empty();
 reset();selected=100;update_broadcast_camera();check(!set_calls && selected==100);empty();
 reset();update_broadcast_camera();valid_ids[2]=0;TRC_SetEnabled(0);clear_counts();update_broadcast_camera();
 check(!set_calls && selected==8);empty();
 reset();update_broadcast_camera();selected=5;TRC_SetEnabled(0);clear_counts();update_broadcast_camera();
 check(!set_calls && selected==5);empty();
 reset();keep_current=1;update_broadcast_camera();update_broadcast_camera();
 check(set_calls==2 && selected==2 && broadcast_camera.previous_id==2);
 TRC_SetEnabled(0);clear_counts();update_broadcast_camera();check(!set_calls && selected==2);empty();
 // The native void setter may reject a restore while a state gate is closed.
 // Preserve the original ID and retry only on later safe, ready updates.
 reset();update_broadcast_camera();expected_target=2;keep_current=1;TRC_SetEnabled(0);clear_counts();
 update_broadcast_camera();check(set_calls==1 && selected==8 && broadcast_camera.previous_id==2);
 native_ready=0;update_broadcast_camera();check(set_calls==1 && broadcast_camera.previous_id==2);
 native_ready=1;update_broadcast_camera();check(set_calls==2 && selected==8 && broadcast_camera.previous_id==2);
 keep_current=0;update_broadcast_camera();restored(3,2,owner);

 // Replaced owners/contexts get a fresh snapshot; the old owner may be freed.
 reset();update_broadcast_camera();assert(VirtualProtect(owner,4096,PAGE_NOACCESS,&old));
 *(unsigned char **)(image+0xab83850)=replacement;selected=5;clear_counts();update_broadcast_camera();
 check(set_calls==1 && selected==8 && broadcast_camera.owner==replacement && broadcast_camera.previous_id==5);
 expected_target=5;TRC_SetEnabled(0);update_broadcast_camera();restored(2,5,replacement);
 assert(VirtualProtect(owner,4096,PAGE_READWRITE,&old));
 reset();update_broadcast_camera();context_id=18;selected=6;clear_counts();update_broadcast_camera();
 check(set_calls==1 && broadcast_camera.context==18 && broadcast_camera.previous_id==6);
 expected_target=6;TRC_SetEnabled(0);update_broadcast_camera();restored(2,6,owner);
 reset();update_broadcast_camera();context_id=18;TRC_SetEnabled(0);clear_counts();update_broadcast_camera();
 check(!set_calls && selected==8);empty();

 assert(VirtualFree(replacement,0,MEM_RELEASE));assert(VirtualFree(owner,0,MEM_RELEASE));
 assert(VirtualFree(image,0,MEM_RELEASE));
 printf("PASS: %u native Broadcast wrapper checks; exact setter ABI, both modes, readiness/eligibility/validity, read-only inputs, guard/refusal paths, non-redundant activation, restoration and replaced/null context handling. Synthetic host only.\n",checks);
 return 0;
}
