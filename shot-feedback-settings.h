#pragma once
#include <stdint.h>
#include <string.h>

// Verified against the December 7, 2026 executable. The caller validates the
// build, object address and readable/writable extent before invoking this helper.
// These are transient HUD preferences, not shot timing or scoring mechanics.
#define TRC_SHOT_FEEDBACK_SLOTS 16u
#define TRC_SHOT_FEEDBACK_STRIDE 0x148u
#define TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET 0x2f44u
#define TRC_SHOT_FEEDBACK_TIMING_OFFSET 0x2f9au
#define TRC_SHOT_FEEDBACK_COVERAGE_OFFSET 0x2f9cu
#define TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET 0x2cccu
#define TRC_SHOT_FEEDBACK_REQUIRED_SIZE 0x42d5u
#define TRC_SHOT_FEEDBACK_ALL_SHOTS 4u

typedef struct {
 unsigned char *owner;
 uint32_t visibility[TRC_SHOT_FEEDBACK_SLOTS];
 unsigned char timing[TRC_SHOT_FEEDBACK_SLOTS];
 unsigned char coverage[TRC_SHOT_FEEDBACK_SLOTS];
 unsigned char presentation;
} TrcShotFeedbackSettings;

static int trc_shot_feedback_settings(TrcShotFeedbackSettings *lease,
 unsigned char *current,int active) {
 // A replacement may already have freed the old object. Forget it without
 // dereferencing it, including when the current pointer becomes NULL.
 if(lease->owner && lease->owner!=current)memset(lease,0,sizeof(*lease));
 if(!current)return 1;
 if(!active && !lease->owner)return 1;

 // Validate the complete record before taking ownership or changing any byte.
 // An invalid field must not leave a partially applied HUD configuration.
 int valid=current[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]<=1;
 for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
  uint32_t visibility;
  memcpy(&visibility,current+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,sizeof(visibility));
  if(visibility>TRC_SHOT_FEEDBACK_ALL_SHOTS ||
     current[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]>1 ||
     current[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]>1)valid=0;
 }
 if(!valid){
  // Never restore into an object whose layout or contents are uncertain.
  if(!active)memset(lease,0,sizeof(*lease));
  return 0;
 }

 if(active){
  if(!lease->owner){
   lease->owner=current;
   lease->presentation=current[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET];
   for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
    memcpy(&lease->visibility[i],current+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,sizeof(lease->visibility[i]));
    lease->timing[i]=current[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE];
    lease->coverage[i]=current[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE];
   }
  }
  current[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=1;
  for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
   uint32_t visibility=TRC_SHOT_FEEDBACK_ALL_SHOTS;
   memcpy(current+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,&visibility,sizeof(visibility));
   current[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=1;
   current[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=1;
  }
 }else{
  // Release only values still owned by this lease. Keep later native/user
  // changes instead of replacing them with the original snapshot.
  if(current[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]==1)
   current[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=lease->presentation;
  for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
   uint32_t visibility;
   memcpy(&visibility,current+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,sizeof(visibility));
   if(visibility==TRC_SHOT_FEEDBACK_ALL_SHOTS)
    memcpy(current+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,&lease->visibility[i],sizeof(visibility));
   if(current[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]==1)
    current[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=lease->timing[i];
   if(current[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]==1)
    current[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=lease->coverage[i];
  }
  memset(lease,0,sizeof(*lease));
 }
 return 1;
}
