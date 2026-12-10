#pragma once
#include <stdint.h>

// Native factory/resource validation belongs to the caller. This policy only
// chooses an ID; it never dereferences an owner or changes the game itself.
#define TRC_BROADCAST_CAMERA_ID 8
#define TRC_CAMERA_NO_CHANGE (-1)

typedef struct {
 const void *owner;
 uintptr_t context;
 int previous_id;
} TrcBroadcastCameraLease;

static int trc_broadcast_camera_target(TrcBroadcastCameraLease *lease,
 const void *owner,uintptr_t context,int current_id,int active_offline,
 int ready,int broadcast_eligible,int current_valid,int previous_valid) {
 if(!lease)return TRC_CAMERA_NO_CHANGE;
 // A proven replacement may already have destroyed its old camera. Forget
 // it without reading through the saved owner pointer. Temporary unready or
 // invalid camera data is not proof of replacement: keep the first snapshot.
 if(!owner ||
    (lease->owner && (lease->owner!=owner || lease->context!=context)))
  *lease=(TrcBroadcastCameraLease){0};
 if(!owner || !ready || !current_valid || current_id<0)
  return TRC_CAMERA_NO_CHANGE;

 if(active_offline){
  if(!broadcast_eligible){
   return TRC_CAMERA_NO_CHANGE;
  }
  // Take one snapshot per eligible context, including an already selected
  // Broadcast camera. Repeated updates must not replace the original ID.
  if(!lease->owner)
   *lease=(TrcBroadcastCameraLease){owner,context,current_id};
  return current_id==TRC_BROADCAST_CAMERA_ID?
   TRC_CAMERA_NO_CHANGE:TRC_BROADCAST_CAMERA_ID;
 }

 int restore=TRC_CAMERA_NO_CHANGE;
 // Release only a selection still owned by this lease. A later native/user
 // selection is preserved, and an unavailable previous preset is not called.
 if(lease->owner && current_id==TRC_BROADCAST_CAMERA_ID && previous_valid &&
    lease->previous_id>=0 && lease->previous_id!=current_id)
  restore=lease->previous_id;
 // The native void setter may refuse during a state transition. Keep the
 // snapshot until a later ready observation confirms a non-Broadcast ID.
 if(restore!=TRC_CAMERA_NO_CHANGE)return restore;
 *lease=(TrcBroadcastCameraLease){0};
 return restore;
}
