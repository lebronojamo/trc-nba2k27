#undef NDEBUG
#include <assert.h>
#include <stdio.h>
#include "shot-feedback-settings.h"

enum { BUFFER_SIZE=TRC_SHOT_FEEDBACK_REQUIRED_SIZE+32u };
static unsigned char image[BUFFER_SIZE],original[BUFFER_SIZE],expected[BUFFER_SIZE],other[BUFFER_SIZE];

static void put_visibility(unsigned char *p,unsigned i,uint32_t value){
 memcpy(p+TRC_SHOT_FEEDBACK_VISIBILITY_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE,&value,sizeof(value));
}
static void fixture(unsigned char *p){
 memset(p,0xa5,BUFFER_SIZE);
 p[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=0;
 for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
  put_visibility(p,i,i%5u);
  p[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=(unsigned char)(i%2u);
  p[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=(unsigned char)((i+1u)%2u);
 }
}
static void force_expected(unsigned char *p){
 p[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=1;
 for(unsigned i=0;i<TRC_SHOT_FEEDBACK_SLOTS;i++){
  put_visibility(p,i,TRC_SHOT_FEEDBACK_ALL_SHOTS);
  p[TRC_SHOT_FEEDBACK_TIMING_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=1;
  p[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+i*TRC_SHOT_FEEDBACK_STRIDE]=1;
 }
}
static void clear_lease(const TrcShotFeedbackSettings *lease){
 const TrcShotFeedbackSettings empty={0};
 assert(!memcmp(lease,&empty,sizeof(empty)));
}
int main(void){
 _Static_assert(TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+(TRC_SHOT_FEEDBACK_SLOTS-1u)*TRC_SHOT_FEEDBACK_STRIDE+1u==TRC_SHOT_FEEDBACK_REQUIRED_SIZE,"HUD extent must include last slot");
 TrcShotFeedbackSettings lease={0};
 fixture(image);memcpy(original,image,BUFFER_SIZE);memcpy(expected,image,BUFFER_SIZE);force_expected(expected);
 assert(trc_shot_feedback_settings(&lease,image,1));
 assert(lease.owner==image && !memcmp(image,expected,BUFFER_SIZE));
 assert(trc_shot_feedback_settings(&lease,image,1));
 assert(!memcmp(image,expected,BUFFER_SIZE));
 // Reapplication must retain the first originals, not snapshot forced values.
 put_visibility(image,15,2);image[TRC_SHOT_FEEDBACK_TIMING_OFFSET]=0;
 assert(trc_shot_feedback_settings(&lease,image,1));
 assert(!memcmp(image,expected,BUFFER_SIZE));
 assert(trc_shot_feedback_settings(&lease,image,0));
 assert(!memcmp(image,original,BUFFER_SIZE));clear_lease(&lease);
 assert(trc_shot_feedback_settings(&lease,image,0));
 assert(!memcmp(image,original,BUFFER_SIZE));clear_lease(&lease);

 // Every field type can reject even at the last slot without partial writes.
 for(unsigned bad=0;bad<4;bad++){
  fixture(image);
  if(bad==0)image[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=2;
  if(bad==1)put_visibility(image,15,5);
  if(bad==2)image[TRC_SHOT_FEEDBACK_TIMING_OFFSET+15u*TRC_SHOT_FEEDBACK_STRIDE]=2;
  if(bad==3)image[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET+15u*TRC_SHOT_FEEDBACK_STRIDE]=2;
  memcpy(expected,image,BUFFER_SIZE);
  assert(!trc_shot_feedback_settings(&lease,image,1));
  assert(!memcmp(image,expected,BUFFER_SIZE));clear_lease(&lease);
 }

 // Restore only forced values, preserving valid later edits to each field type.
 fixture(image);image[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=1;
 memcpy(expected,image,BUFFER_SIZE);
 assert(trc_shot_feedback_settings(&lease,image,1));
 put_visibility(image,0,2);put_visibility(expected,0,2);
 image[TRC_SHOT_FEEDBACK_TIMING_OFFSET+TRC_SHOT_FEEDBACK_STRIDE]=0;
 expected[TRC_SHOT_FEEDBACK_TIMING_OFFSET+TRC_SHOT_FEEDBACK_STRIDE]=0;
 image[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET]=0;expected[TRC_SHOT_FEEDBACK_COVERAGE_OFFSET]=0;
 image[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=0;expected[TRC_SHOT_FEEDBACK_PRESENTATION_OFFSET]=0;
 assert(trc_shot_feedback_settings(&lease,image,0));
 assert(!memcmp(image,expected,BUFFER_SIZE));clear_lease(&lease);

 // Replacing or losing an owner must not dereference a stale pointer.
 lease.owner=(unsigned char *)(uintptr_t)1;fixture(other);memcpy(original,other,BUFFER_SIZE);
 assert(trc_shot_feedback_settings(&lease,other,1));assert(lease.owner==other);
 assert(trc_shot_feedback_settings(&lease,other,0));
 assert(!memcmp(other,original,BUFFER_SIZE));clear_lease(&lease);
 lease.owner=(unsigned char *)(uintptr_t)1;
 assert(trc_shot_feedback_settings(&lease,0,1));clear_lease(&lease);

 // A live old buffer stays untouched after a replacement; disable takes no
 // ownership of a replacement object and cannot write an old snapshot into it.
 fixture(image);fixture(other);memcpy(original,other,BUFFER_SIZE);
 assert(trc_shot_feedback_settings(&lease,image,1));memcpy(expected,image,BUFFER_SIZE);
 assert(trc_shot_feedback_settings(&lease,other,0));clear_lease(&lease);
 assert(!memcmp(image,expected,BUFFER_SIZE));assert(!memcmp(other,original,BUFFER_SIZE));

 // Uncertain contents prevent writes both during reapply and during release.
 fixture(image);assert(trc_shot_feedback_settings(&lease,image,1));
 put_visibility(image,15,9);memcpy(expected,image,BUFFER_SIZE);
 assert(!trc_shot_feedback_settings(&lease,image,1));assert(!memcmp(image,expected,BUFFER_SIZE));
 assert(!trc_shot_feedback_settings(&lease,image,0));assert(!memcmp(image,expected,BUFFER_SIZE));clear_lease(&lease);
 puts("PASS: all 16 native HUD slots, exact byte boundaries, repeated activation, original restoration, validation before writes, replacement/null owners and foreign-change preservation. Synthetic settings buffers only.");
 return 0;
}
