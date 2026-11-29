#pragma once
// Default builds own the three runtime-tested presentation preferences.
// Additional camera/reaction preferences require an explicit experimental build.
// The shot-completion wait,
// attempt count, shooting difficulty and release input are never written here.
#if defined(TRC_EXPERIMENTAL_PRESENTATION_PREFS) && !defined(TRC_TESTED_PRESENTATION_ONLY)
#define TRC_PRESENTATION_FIELD_COUNT 6
#else
#define TRC_PRESENTATION_FIELD_COUNT 3
#endif
typedef struct {
 unsigned char *owner;
 unsigned char routines,pre_routine,multi_actor_reactions;
 unsigned camera_cuts,cinematic_cuts,scorers_table_cuts;
} TrcFreeThrowSettings;
static void trc_free_throw_settings(TrcFreeThrowSettings *lease,
 unsigned char *current,int active) {
 // A replaced settings object is no longer ours to dereference or restore.
 if(lease->owner && lease->owner!=current)memset(lease,0,sizeof(*lease));
 if(!current)return;
 if(active){
  unsigned camera,cinematic,scorers;
  memcpy(&camera,current+0x8b8,sizeof(camera));
  memcpy(&cinematic,current+0x59c,sizeof(cinematic));
  memcpy(&scorers,current+0x5b8,sizeof(scorers));
  if(current[0x964]>1 || current[0xb1e]>1 || camera>1)return;
#if TRC_PRESENTATION_FIELD_COUNT == 6
  if(current[0xb1d]>1 || cinematic>1 || scorers>1)return;
#endif
  if(!lease->owner){lease->owner=current;lease->routines=current[0x964];lease->pre_routine=current[0xb1e];lease->camera_cuts=camera;lease->multi_actor_reactions=current[0xb1d];lease->cinematic_cuts=cinematic;lease->scorers_table_cuts=scorers;}
  current[0x964]=0; // GameData_FreeThrowRoutines: use the native abbreviated path.
  current[0xb1e]=1; // GameData_IgnoreFreeThrowPreRoutine.
  camera=0;memcpy(current+0x8b8,&camera,sizeof(camera)); // GameData_FreeThrowCameraCuts.
#if TRC_PRESENTATION_FIELD_COUNT == 6
  current[0xb1d]=1; // DisableMultiActorFreeThrowReactions: native reaction selection/cleanup.
  memcpy(current+0x59c,&camera,sizeof(camera)); // CameraInGameCinematicCutsAllowed.
  memcpy(current+0x5b8,&camera,sizeof(camera)); // CameraScorersTableSubsCutsAllowed.
#endif
 }else if(lease->owner){
  // Preserve any subsequent native/user change rather than overwriting it.
  if(current[0x964]==0)current[0x964]=lease->routines;
  if(current[0xb1e]==1)current[0xb1e]=lease->pre_routine;
#if TRC_PRESENTATION_FIELD_COUNT == 6
  if(current[0xb1d]==1)current[0xb1d]=lease->multi_actor_reactions;
#endif
  unsigned camera;memcpy(&camera,current+0x8b8,sizeof(camera));
  if(camera==0)memcpy(current+0x8b8,&lease->camera_cuts,sizeof(camera));
#if TRC_PRESENTATION_FIELD_COUNT == 6
  memcpy(&camera,current+0x59c,sizeof(camera));
  if(camera==0)memcpy(current+0x59c,&lease->cinematic_cuts,sizeof(camera));
  memcpy(&camera,current+0x5b8,sizeof(camera));
  if(camera==0)memcpy(current+0x5b8,&lease->scorers_table_cuts,sizeof(camera));
#endif
  memset(lease,0,sizeof(*lease));
 }
}
