#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "broadcast-camera-policy.h"

static unsigned checks;
static unsigned char first_owner,second_owner;
static void check(int condition){assert(condition);checks++;}
static void empty(const TrcBroadcastCameraLease *lease){
 check(!lease->owner && !lease->context && !lease->previous_id);
}
static int choose(TrcBroadcastCameraLease *lease,const void *owner,uintptr_t context,
 int current,int active,int ready,int eligible,int current_valid,int previous_valid){
 return trc_broadcast_camera_target(lease,owner,context,current,active,ready,
                                   eligible,current_valid,previous_valid);
}
int main(void){
 TrcBroadcastCameraLease lease={0};
 check(choose(&lease,&first_owner,0,2,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(&lease,&first_owner,0,2,1,1,1,1,1)==8);
 check(lease.owner==&first_owner && lease.context==0 && lease.previous_id==2);
 // Native selection can be delayed: retries retain the first previous ID.
 check(choose(&lease,&first_owner,0,3,1,1,1,1,1)==8);check(lease.previous_id==2);
 for(unsigned i=0;i<32;i++){
  check(choose(&lease,&first_owner,0,8,1,1,1,1,1)==TRC_CAMERA_NO_CHANGE);
  check(lease.previous_id==2);
 }
 check(choose(&lease,&first_owner,0,8,0,1,1,1,1)==2);
 check(lease.owner==&first_owner && lease.previous_id==2);
 check(choose(&lease,&first_owner,0,2,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(&lease,&first_owner,0,8,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);

 // Broadcast was already equipped: activating and releasing does not recreate it.
 check(choose(&lease,&first_owner,17,8,1,1,1,1,1)==TRC_CAMERA_NO_CHANGE);
 check(lease.previous_id==8);
 check(choose(&lease,&first_owner,17,8,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);

 // A later selection survives release, and invalid previous IDs are not restored.
 check(choose(&lease,&first_owner,17,4,1,1,1,1,1)==8);
 check(choose(&lease,&first_owner,17,6,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(&lease,&first_owner,17,4,1,1,1,1,0)==8);
 check(choose(&lease,&first_owner,17,8,0,1,1,1,0)==TRC_CAMERA_NO_CHANGE);empty(&lease);

 // Temporary readiness, current-data or eligibility failures keep the first
 // snapshot without requesting any change, so a later disable can restore it.
 for(unsigned bad=0;bad<4;bad++){
  check(choose(&lease,&first_owner,17,2,1,1,1,1,1)==8);
  int ready=bad!=0,eligible=bad!=1,current_valid=bad!=2,current=bad==3?-1:8;
  check(choose(&lease,&first_owner,17,current,1,ready,eligible,current_valid,1)==TRC_CAMERA_NO_CHANGE);
  check(lease.owner==&first_owner && lease.context==17 && lease.previous_id==2);
  check(choose(&lease,&first_owner,17,8,0,1,1,1,1)==2);
  check(lease.owner==&first_owner && lease.previous_id==2);
  check(choose(&lease,&first_owner,17,2,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 }
 check(choose(&lease,&first_owner,17,8,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 // A known context replacement is still discarded while temporarily unready.
 check(choose(&lease,&first_owner,17,2,1,1,1,1,1)==8);
 check(choose(&lease,&first_owner,18,8,1,0,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);

 // Owner/context replacements never restore an old context's camera.
 check(choose(&lease,&first_owner,17,2,1,1,1,1,1)==8);
 check(choose(&lease,&second_owner,17,3,1,1,1,1,1)==8);
 check(lease.owner==&second_owner && lease.previous_id==3);
 check(choose(&lease,&second_owner,17,8,0,1,1,1,1)==3);
 check(lease.owner==&second_owner && lease.previous_id==3);
 check(choose(&lease,&second_owner,17,3,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(&lease,&first_owner,17,2,1,1,1,1,1)==8);
 check(choose(&lease,&first_owner,18,5,1,1,1,1,1)==8);
 check(lease.context==18 && lease.previous_id==5);
 check(choose(&lease,&first_owner,18,8,0,1,1,1,1)==5);
 check(lease.owner==&first_owner && lease.previous_id==5);
 check(choose(&lease,&first_owner,18,5,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(&lease,&first_owner,17,2,1,1,1,1,1)==8);
 check(choose(&lease,&second_owner,18,8,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);

 // Invalid saved pointers are identity tags only; null/replacement never dereferences them.
 lease=(TrcBroadcastCameraLease){(const void *)(uintptr_t)1,99,2};
 check(choose(&lease,0,99,8,1,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 lease=(TrcBroadcastCameraLease){(const void *)(uintptr_t)1,99,2};
 check(choose(&lease,&first_owner,0,8,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 check(choose(0,&first_owner,0,8,1,1,1,1,1)==TRC_CAMERA_NO_CHANGE);
 // A void native setter can reject restoration. Retry the same original ID
 // while Broadcast remains observed, then release once restoration is seen.
 check(choose(&lease,&first_owner,17,4,1,1,1,1,1)==8);
 for(unsigned attempt=0;attempt<3;attempt++){
  check(choose(&lease,&first_owner,17,8,0,1,1,1,1)==4);
  check(lease.owner==&first_owner && lease.previous_id==4);
 }
 check(choose(&lease,&first_owner,17,4,0,1,1,1,1)==TRC_CAMERA_NO_CHANGE);empty(&lease);
 printf("PASS: %u Broadcast camera policy checks; first snapshot retained through temporary unready/invalid states, already-Broadcast avoids recreation, replaced/null contexts dropped, owned release restored and foreign changes preserved. Pure policy only.\n",checks);
 return 0;
}
