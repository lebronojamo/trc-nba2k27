// Internal test build. The custom loader must explicitly call
// TRC_Initialize; importing this DLL alone does not patch the game.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <bcrypt.h>
#include <stdint.h>
#include <string.h>
#include "policy.h"
#include "telemetry.h"
#include "free-throw-settings.h"
#include "huddle-delay.h"
#include "shot-feedback-settings.h"
#include "broadcast-camera-policy.h"
#include "broadcast-camera-contract.generated.h"
typedef void (*UpdateFn)(void *,float);
typedef void (*RequestFn)(void *,unsigned char);
typedef unsigned char (*OnlineFn)(void *);
typedef unsigned char (*ActionDoneFn)(void *,unsigned char);
typedef uint32_t *(*SelectFlowFn)(void *,uint32_t *,unsigned);
typedef int32_t (*CameraIdFn)(void);
typedef unsigned char (*CameraReadyFn)(void);
typedef unsigned char (*CameraValidFn)(int32_t);
typedef void (*CameraSetFn)(int32_t,unsigned char,unsigned char,unsigned char,const void *,uint32_t);
static unsigned char *image;
static UpdateFn original_update;
static RequestFn request_normal;
static OnlineFn is_online;
static SelectFlowFn original_select_flow;
static CameraIdFn camera_active_id,camera_context;
static CameraReadyFn camera_ready;
static CameraValidFn camera_valid;
static CameraSetFn camera_set_active;
static ActionDoneFn original_action_done[TRC_ACTION_COUNT];
static volatile LONG enabled, initialized;
static volatile LONG init_stage;
static volatile LONG64 update_count, target_count, request_count, rejected_count;
static _Thread_local int in_update;
static _Thread_local void *action_module;
static _Thread_local void *action_log_state;
static _Thread_local uint32_t action_log_mask;
static _Thread_local struct {
 void *root,*state;
 uint32_t flow,id;
 float authored_minimum;
} scoped_viewing_minimum;
static SRWLOCK event_lock=SRWLOCK_INIT;
static TrcEvent events[128];
static unsigned event_read,event_count;
static uint32_t last_flow,last_state,requested_flow,requested_state;
static void *last_module,*last_state_address;
static float last_elapsed;
static TrcSnapshot last_snapshot;
static TrcFreeThrowSettings free_throw_settings;
static TrcShotFeedbackSettings shot_feedback_settings;
static TrcBroadcastCameraLease broadcast_camera;
static void record_event(const TrcSnapshot *s,uint32_t flags) {
 if(!TryAcquireSRWLockExclusive(&event_lock))return; // Never wait on logging in game update.
 unsigned position=(event_read+event_count)%128;
 if(event_count==128){event_read=(event_read+1)%128;}else event_count++;
 events[position]=(TrcEvent){GetTickCount64(),s->flow,s->state,flags,s->elapsed,s->minimum,s->maximum};
 ReleaseSRWLockExclusive(&event_lock);
}

static int readable(const void *address,size_t length) {
 uintptr_t start=(uintptr_t)address,end=start+length;
 if(!start || end<start) return 0;
 while(start<end) {
  MEMORY_BASIC_INFORMATION m;
  if(!VirtualQuery((const void *)start,&m,sizeof(m)) || m.State!=MEM_COMMIT ||
      (m.Protect&(PAGE_NOACCESS|PAGE_GUARD))) return 0;
  uintptr_t next=(uintptr_t)m.BaseAddress+m.RegionSize;
  if(next<=start) return 0;start=next;
 }
 return 1;
}
static int fingerprints_match(void) {
 BCRYPT_ALG_HANDLE alg=0;
 if(BCryptOpenAlgorithmProvider(&alg,BCRYPT_SHA256_ALGORITHM,0,0)<0) return 0;
 int ok=1;
 for(size_t i=0;i<sizeof(trc_fingerprints)/sizeof(trc_fingerprints[0]);i++) {
  const TrcFingerprint *f=&trc_fingerprints[i];unsigned char hash[32];
  if(!readable(image+f->rva,f->length) || BCryptHash(alg,0,0,image+f->rva,f->length,hash,32)<0 || memcmp(hash,f->hash,32)){ok=0;break;}
 }
 BCryptCloseAlgorithmProvider(alg,0);return ok;
}
// Custom break rendering and scene diagnostics removed from the shipping build.
// The native factory asks this selector BEFORE constructing/preloading a root.
// Keep its script event and return ABI, then choose the stock short pregame.
// No active flow, state, gameplay clock or setup action is bypassed here.
static uint32_t *select_flow_hook(void *module,uint32_t *out,unsigned kind){
 uint32_t *result=original_select_flow(module,out,kind);
 if(InterlockedCompareExchange(&enabled,0,0)!=2 || result!=out ||
    !readable(out,sizeof(*out)) || !readable(module,0x60))return result;
 unsigned char *m=module;
 // Preload can legitimately run while Loading is active. These are the
 // selector's output bytes, not the active root/transition/skip flags.
 if(*(void **)m!=image+0x6cb7b18)return result;
 // Use the game's complete short-halftime route before construction. Its
 // setup and return sequences match the standard route; the native story
 // condition remains authoritative. Never omit individual studio lifecycle
 // actions from an otherwise standard halftime sequence.
 if(kind>0&&kind<8&&*out==0x950f4bf5u){
  if(is_online(0))return result;
  TrcSnapshot s={.flow=*out,.state=0x87ad08a0u,.elapsed=(float)kind,.enabled=1,.offline=1};
  *out=0x87ad08a0u;record_event(&s,TRC_EVENT_FLOW_SELECTION|TRC_EVENT_OFFLINE);return result;
 }
 if(kind!=0)return result;
 int known=0;
 for(unsigned i=0;i<sizeof(trc_pregame_sources)/sizeof(trc_pregame_sources[0]);i++)if(*out==trc_pregame_sources[i]){known=1;break;}
 if(!known || is_online(0))return result;
 TrcSnapshot s={.flow=*out,.state=0x8f8a6096u,.enabled=1,.offline=1};
 *out=0x8f8a6096u; // PregameStraightToTip retains setup, warp and game-start actions.
 record_event(&s,TRC_EVENT_FLOW_SELECTION|TRC_EVENT_OFFLINE);
 return result;
}
// Supply the existing native IsDone skip argument only for audited
// presentation actions that belong to the CURRENT known state. The native
// return value, cleanup, minimum duration and other actions remain authoritative.
static int action_skip_allowed(void *action,unsigned kind,TrcSnapshot *snapshot) {
 if(kind>=TRC_ACTION_COUNT || !in_update || !action_module || InterlockedCompareExchange(&enabled,0,0)!=2)return 0;
 unsigned char *m=action_module;
 if(!readable(m,0x60) || *(void **)(m+0x18) || m[0x5b])return 0;
 unsigned char *root=*(unsigned char **)(m+0x10);
 if(!readable(root,0x1e0) || *(void **)root!=image+0x6cb6ba8 || root[0x10]!=1)return 0;
 unsigned char *state=*(unsigned char **)(root+0x1d8);
 if(!readable(state,0xd0) || *(void **)state!=image+0x6cb7638 || state[0xbc]!=1)return 0;
 uint32_t flow=*(uint32_t *)(root+0x14),id=*(uint32_t *)(state+0x40);
 float elapsed=*(float *)(state+0xb8),minimum=*(float *)(state+0xb0);
 if(!isfinite(elapsed) || !isfinite(minimum) || minimum<0 || elapsed<minimum)return 0;
 float authored_minimum=minimum;
 if(minimum==0 && scoped_viewing_minimum.root==root && scoped_viewing_minimum.state==state &&
    scoped_viewing_minimum.flow==flow && scoped_viewing_minimum.id==id)
  authored_minimum=scoped_viewing_minimum.authored_minimum;
 int known=0;
 for(size_t i=0;i<sizeof(trc_action_rules)/sizeof(trc_action_rules[0]);i++){
  const TrcActionRule *r=&trc_action_rules[i];
  if(r->flow==flow && r->state==id && r->kind==kind && fabsf(r->minimum-authored_minimum)<0.0001f){known=1;break;}
 }
 if(!known || !readable(action,0x38) || *(void **)action!=image+trc_action_methods[kind].vtable || is_online(0))return 0;
 unsigned char *node=*(unsigned char **)(state+0x78),*sentinel=state+0x48;
 for(unsigned n=0;node!=sentinel && n<256;n++){
  if(!readable(node,0x38))return 0;
  if(node==action){
   *snapshot=(TrcSnapshot){.flow=flow,.state=id,.elapsed=elapsed,.minimum=minimum,.maximum=*(float *)(state+0xb4),.enabled=1,.offline=1,.active=1,.button=state[0xbd]==1};
   if(action_log_state!=state){action_log_state=state;action_log_mask=0;}
   return 1;
  }
  node=*(unsigned char **)(node+0x30);
 }
 return 0;
}
static unsigned char action_done(void *action,unsigned char skip,unsigned kind){
 TrcSnapshot s;
 if(!skip && action_skip_allowed(action,kind,&s)){
  skip=1;
  if(!(action_log_mask&(1u<<kind))){record_event(&s,TRC_EVENT_ACTION_REQUEST|TRC_EVENT_OFFLINE|(kind<<8));action_log_mask|=1u<<kind;}
 }
 return original_action_done[kind](action,skip);
}
static unsigned char highlight_done(void *action,unsigned char skip){return action_done(action,skip,0);}
static unsigned char studio_highlight_done(void *action,unsigned char skip){return action_done(action,skip,1);}
static unsigned char studio_outro_done(void *action,unsigned char skip){return action_done(action,skip,2);}
static unsigned char breakshell_done(void *action,unsigned char skip){return action_done(action,skip,3);}
static void update_free_throw_settings(void){
 if(!readable(image+0xab83850,sizeof(void *)))return;
 unsigned char *settings=*(unsigned char **)(image+0xab83850);
 MEMORY_BASIC_INFORMATION region;
 if(!settings || !VirtualQuery(settings,&region,sizeof(region)) ||
    region.State!=MEM_COMMIT || (region.Protect&(PAGE_GUARD|PAGE_NOACCESS)) ||
    !(region.Protect&(PAGE_READWRITE|PAGE_WRITECOPY)) ||
    (uintptr_t)settings<(uintptr_t)region.BaseAddress ||
    (uintptr_t)settings+0xb1f>(uintptr_t)region.BaseAddress+region.RegionSize){
  memset(&free_throw_settings,0,sizeof(free_throw_settings));return;
 }
 trc_free_throw_settings(&free_throw_settings,settings,
  InterlockedCompareExchange(&enabled,0,0)==2 && !is_online(0));
}
static int writable_settings(const void *address,size_t length){
 uintptr_t start=(uintptr_t)address,end=start+length;
 if(!start || end<start)return 0;
 while(start<end){
  MEMORY_BASIC_INFORMATION region;
  if(!VirtualQuery((const void *)start,&region,sizeof(region)) ||
     region.State!=MEM_COMMIT || (region.Protect&(PAGE_GUARD|PAGE_NOACCESS)) ||
     !(region.Protect&(PAGE_READWRITE|PAGE_WRITECOPY)))return 0;
  uintptr_t next=(uintptr_t)region.BaseAddress+region.RegionSize;
  if(next<=start)return 0;
  start=next;
 }
 return 1;
}
static void update_shot_feedback_settings(void){
 // These fields belong to the current match's GameData. The native accessors
 // and ALL_SHOTS enum policy are fingerprinted before the update hook starts.
 if(!readable(image+0xab83850,sizeof(void *)))return;
 unsigned char *settings=*(unsigned char **)(image+0xab83850);
 if(!writable_settings(settings,TRC_SHOT_FEEDBACK_REQUIRED_SIZE)){
  memset(&shot_feedback_settings,0,sizeof(shot_feedback_settings));return;
 }
 // Both scoreboard-only and auto-skip modes equip the game's own HUD. Profile
 // saves, shot input, timing windows and CPU shot calculation are untouched.
 trc_shot_feedback_settings(&shot_feedback_settings,settings,
  InterlockedCompareExchange(&enabled,0,0)!=0 && !is_online(0));
}
static void update_broadcast_camera(void){
 // Use the same transient selector and rebuild/cut arguments as the native
 // Camera menu. Persistent saved-camera/profile wrappers are never called.
 if(!camera_active_id || !camera_context || !camera_ready || !camera_valid ||
    !camera_set_active || !is_online)return;
 // Going online abandons this offline lease without invoking any camera API,
 // including a restore. This gate must precede eligibility and setter calls.
 if(is_online(0)){
  memset(&broadcast_camera,0,sizeof(broadcast_camera));return;
 }
 // An unreadable pointer slot does not prove that its old owner was replaced.
 if(!readable(image+0xab83850,sizeof(void *)))return;
 const void *owner=*(void **)(image+0xab83850);
 if(!owner || (broadcast_camera.owner && broadcast_camera.owner!=owner))
  memset(&broadcast_camera,0,sizeof(broadcast_camera));
 if(!readable(owner,1))return;
 // Native cuts/replays and our own rebuild can temporarily make the camera
 // unavailable. Keep the original snapshot until readiness returns, then
 // compare the context before using it. Never call a getter while unready.
 if(!readable(image+TRC_CAMERA_INITIALIZED_RVA,1) || image[TRC_CAMERA_INITIALIZED_RVA]!=1 ||
    !readable(image+TRC_CAMERA_OVERRIDE_RVA,1) || image[TRC_CAMERA_OVERRIDE_RVA]!=0 ||
    !camera_ready())return;
 int32_t context=camera_context(),current=camera_active_id();
 int current_valid=current>=0 && camera_valid(current);
 int eligible=camera_valid(TRC_BROADCAST_CAMERA_ID);
 int previous_valid=broadcast_camera.owner==owner &&
  broadcast_camera.context==(uintptr_t)(uint32_t)context &&
  broadcast_camera.previous_id>=0 && camera_valid(broadcast_camera.previous_id);
 int active=InterlockedCompareExchange(&enabled,0,0)!=0;
 int target=trc_broadcast_camera_target(&broadcast_camera,owner,(uintptr_t)(uint32_t)context,
  current,active,1,eligible,current_valid,previous_valid);
 if(target!=TRC_CAMERA_NO_CHANGE)
  camera_set_active(target,1,1,0,image+TRC_CAMERA_MENU_FILE_RVA,TRC_CAMERA_MENU_LINE);
}
static void update_hook(void *module,float delta) {
 InterlockedIncrement64(&update_count);
 if(in_update){void *saved=action_module;action_module=0;original_update(module,delta);action_module=saved;return;}
 in_update=1;
 if(InterlockedCompareExchange(&trc_protection_fault,0,0))InterlockedExchange(&enabled,0);
 memset(&scoped_viewing_minimum,0,sizeof scoped_viewing_minimum);
 update_free_throw_settings();
 update_shot_feedback_settings();
 if(readable(image+0x7ea4db0,8) && readable(image+0x7ef0628,8))
  set_huddle_delay_tables(image,InterlockedCompareExchange(&enabled,0,0)==2 && !is_online(0));
 if(InterlockedCompareExchange(&trc_protection_fault,0,0)){
  InterlockedExchange(&enabled,0);update_free_throw_settings();update_shot_feedback_settings();
 }
 unsigned char *minimum_state=0,*minimum_root=0;
 float saved_minimum=0;
 uint32_t minimum_state_id=0,minimum_flow_id=0;
 int observed=0;
 if(InterlockedCompareExchange(&enabled,0,0)) {
  unsigned char *m=module;
  if(readable(m,0x60)) {
   unsigned char *root=*(unsigned char **)(m+0x10);
   if(readable(root,0x1e0) && *(void **)root==image+0x6cb6ba8 && root[0x10]==1) {
    unsigned char *state=*(unsigned char **)(root+0x1d8);
    if(readable(state,0xd0) && *(void **)state==image+0x6cb7638) {
     uint32_t flow=*(uint32_t *)(root+0x14), id=*(uint32_t *)(state+0x40);
     int known=0;
     for(size_t i=0;i<sizeof(trc_rules)/sizeof(trc_rules[0]);i++)if(trc_rules[i].flow==flow && trc_rules[i].state==id){known=1;break;}
     // Observe unknown flows as well, but never add them to the skip policy.
     // Free-throw legacy actions and alternate halftime routes need runtime
     // identification before any presentation changes are authorized by code.
     if(flow) {
      observed=1;
      if(known)InterlockedIncrement64(&target_count);
      TrcSnapshot s={.flow=flow,.state=id,.elapsed=*(float *)(state+0xb8),
       .minimum=*(float *)(state+0xb0),.maximum=*(float *)(state+0xb4),
       .enabled=InterlockedCompareExchange(&enabled,0,0)==2,.offline=!is_online(0),.active=state[0xbc]==1,
       .button=state[0xbd]==1,.transition=*(void **)(m+0x18)!=0,
       .whole_flow_requested=m[0x5b]!=0};
      uint32_t flags=(s.offline?TRC_EVENT_OFFLINE:0)|(s.button?TRC_EVENT_BUTTON:0)|(known?0:TRC_EVENT_UNKNOWN_FLOW_STATE);
      if(module!=last_module || state!=last_state_address || s.flow!=last_flow || s.state!=last_state || s.elapsed<last_elapsed){record_event(&s,flags|TRC_EVENT_STATE);last_flow=s.flow;last_state=s.state;requested_flow=requested_state=0;action_log_state=0;action_log_mask=0;}
      last_module=module;last_state_address=state;last_elapsed=s.elapsed;
      last_snapshot=s;
      int remove_delay=trc_remove_timeout_presentation_delay(&s) || trc_remove_break_presentation_delay(&s);
      if(remove_delay){
       minimum_state=state;minimum_root=root;saved_minimum=s.minimum;minimum_state_id=id;minimum_flow_id=flow;
       // Scoped presentation eligibility only. Neither elapsed time, gameplay
       // clocks nor native timeout-duration/rule fields are written.
       *(float *)(state+0xb0)=0;
       scoped_viewing_minimum.root=root;scoped_viewing_minimum.state=state;
       scoped_viewing_minimum.flow=flow;scoped_viewing_minimum.id=id;
       scoped_viewing_minimum.authored_minimum=saved_minimum;
      }
      if(remove_delay || trc_decide(&s)==TRC_REQUEST_NORMAL_SKIP) {
       // DL=0 invokes only the game's guarded per-state request. Never use DL=1.
       request_normal(module,0);InterlockedIncrement64(&request_count);
       if(s.flow!=requested_flow || s.state!=requested_state){record_event(&s,flags|TRC_EVENT_REQUEST|(m[0x58]?TRC_EVENT_ACCEPTED:0)|(remove_delay?TRC_EVENT_PRESENTATION_DELAY_REMOVED:0));requested_flow=s.flow;requested_state=s.state;}
      } else InterlockedIncrement64(&rejected_count);
     }
    }
   }
  }
 }
 // A later timeout may reuse the same flow, state and object addresses.
 // Leaving the observed flow must end this visit's telemetry deduplication.
 if(!observed){
  if(last_module)record_event(&last_snapshot,TRC_EVENT_EXIT|(last_snapshot.offline?TRC_EVENT_OFFLINE:0)|(last_snapshot.button?TRC_EVENT_BUTTON:0));
  last_module=last_state_address=0;last_flow=last_state=requested_flow=requested_state=0;last_elapsed=0;
  action_log_state=0;action_log_mask=0;
 }
 action_module=module;
 original_update(module,delta);
 action_module=0;
 memset(&scoped_viewing_minimum,0,sizeof scoped_viewing_minimum);
 // ExitFlow cf3a40 destroys the root and its states. Never dereference a saved
 // state after that exit. Ordinary state/sequence transitions retain the root's
 // state collection; restore its original presentation minimum before returning.
 if(minimum_state && *(void **)((unsigned char *)module+0x10)==minimum_root &&
    readable(minimum_root,0x1e0) && *(void **)minimum_root==image+0x6cb6ba8 &&
    *(uint32_t *)(minimum_root+0x14)==minimum_flow_id &&
    readable(minimum_state,0xd0) && *(void **)minimum_state==image+0x6cb7638 &&
    *(uint32_t *)(minimum_state+0x40)==minimum_state_id &&
    *(float *)(minimum_state+0xb0)==0)
  *(float *)(minimum_state+0xb0)=saved_minimum;
 // Run after the native presentation update, with the reentrancy guard still
 // held. Native readiness excludes loading/overridden camera states.
 update_broadcast_camera();
 in_update=0;
}
static int replace_slot(void **slot,void *expected,void *replacement){
 return trc_exchange_u64((volatile LONG64 *)slot,(LONG64)(uintptr_t)expected,(LONG64)(uintptr_t)replacement);
}
__declspec(dllexport) int TRC_Initialize(void) {
 if(InterlockedCompareExchange(&initialized,1,0)) return 0;
 InterlockedExchange(&init_stage,1);
 // Fail closed if anti-cheat is loaded. No bypass, service control or security changes.
 if(GetModuleHandleW(L"EasyAntiCheat_EOS.dll") || GetModuleHandleW(L"EasyAntiCheat.dll")) return 0;
 image=(unsigned char *)GetModuleHandleW(0);
 InterlockedExchange(&init_stage,2);
 if(!readable(image,4096)) return 0;
 IMAGE_DOS_HEADER *dos=(IMAGE_DOS_HEADER *)image;
 if(dos->e_magic!=IMAGE_DOS_SIGNATURE || dos->e_lfanew<0 || dos->e_lfanew>1024*1024) return 0;
 IMAGE_NT_HEADERS64 *pe=(IMAGE_NT_HEADERS64 *)(image+dos->e_lfanew);
 if(!readable(pe,sizeof(*pe)) || pe->Signature!=IMAGE_NT_SIGNATURE ||
   pe->FileHeader.Machine!=IMAGE_FILE_MACHINE_AMD64 ||
   pe->FileHeader.TimeDateStamp!=TRC_PE_TIMESTAMP || pe->OptionalHeader.SizeOfImage!=TRC_IMAGE_SIZE) return 0;
 InterlockedExchange(&init_stage,3);if(!fingerprints_match()) return 0;
 InterlockedExchange(&init_stage,4);
 void **slot=(void **)(image+0x6cb7b18+0xa8);
 if(!readable(slot,sizeof(void *)) || *slot!=image+0xcf3d60) return 0;
 if(*(void **)(image+0x6cb7b18+0x120)!=image+0xcf5e80) return 0;
 void **select_slot=(void **)(image+0x6cb7b18+0x1b8);
 original_select_flow=(SelectFlowFn)(image+0xcf64d0);
 if(!readable(select_slot,sizeof(void *)) || *select_slot!=(void *)original_select_flow)return 0;
 ActionDoneFn action_hooks[TRC_ACTION_COUNT]={highlight_done,studio_highlight_done,studio_outro_done,breakshell_done};
 for(unsigned i=0;i<TRC_ACTION_COUNT;i++){
  void **action_slot=(void **)(image+trc_action_methods[i].vtable+0xb8);
  original_action_done[i]=(ActionDoneFn)(image+trc_action_methods[i].rva);
  if(!readable(action_slot,sizeof(void *)) || *action_slot!=(void *)original_action_done[i])return 0;
 }
 original_update=(UpdateFn)(image+0xcf3d60);
 request_normal=(RequestFn)(image+0xcf5e80);is_online=(OnlineFn)(image+0xfde3e0);
 camera_active_id=(CameraIdFn)(image+TRC_CAMERA_ACTIVE_ID_RVA);
 camera_context=(CameraIdFn)(image+TRC_CAMERA_CONTEXT_RVA);
 camera_ready=(CameraReadyFn)(image+TRC_CAMERA_READY_RVA);
 camera_valid=(CameraValidFn)(image+TRC_CAMERA_VALID_RVA);
 camera_set_active=(CameraSetFn)(image+TRC_CAMERA_SET_ACTIVE_ID_RVA);
 HMODULE pinned;
 InterlockedExchange(&init_stage,5);
 if(!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS|GET_MODULE_HANDLE_EX_FLAG_PIN,(LPCWSTR)update_hook,&pinned)) return 0;
 InterlockedExchange(&init_stage,6);
 if(!replace_slot(slot,(void *)original_update,(void *)update_hook))return 0;
 for(unsigned i=0;i<TRC_ACTION_COUNT;i++){
  InterlockedExchange(&init_stage,7+(LONG)i);
  if(!replace_slot((void **)(image+trc_action_methods[i].vtable+0xb8),(void *)original_action_done[i],(void *)action_hooks[i])){
   // Mode is still disabled. If a rollback CAS loses to a foreign change,
   // retained hooks remain inert forwarders; never overwrite the foreign slot.
   for(unsigned j=0;j<i;j++)replace_slot((void **)(image+trc_action_methods[j].vtable+0xb8),(void *)action_hooks[j],(void *)original_action_done[j]);
   replace_slot(slot,(void *)update_hook,(void *)original_update);
   return 0;
  }
 }
 InterlockedExchange(&init_stage,11);
 if(!replace_slot(select_slot,(void *)original_select_flow,(void *)select_flow_hook)){
  for(unsigned i=0;i<TRC_ACTION_COUNT;i++)replace_slot((void **)(image+trc_action_methods[i].vtable+0xb8),(void *)action_hooks[i],(void *)original_action_done[i]);
  replace_slot(slot,(void *)update_hook,(void *)original_update);
  return 0;
 }
 // The module was pinned before patching and stays loaded even while disabled.
 InterlockedExchange(&init_stage,0);return 1;
}
__declspec(dllexport) LONG TRC_InitStatus(void){return InterlockedCompareExchange(&init_stage,0,0);}
__declspec(dllexport) void TRC_SetEnabled(int value) { InterlockedExchange(&enabled,value&&!InterlockedCompareExchange(&trc_protection_fault,0,0)?2:0); }
__declspec(dllexport) void TRC_SetObserve(void) { InterlockedExchange(&enabled,1); }
__declspec(dllexport) unsigned TRC_ReadEvents(TrcEvent *out,unsigned capacity) {
 if(!out || !capacity || capacity>128 || !TryAcquireSRWLockExclusive(&event_lock))return 0;
 unsigned n=capacity<event_count?capacity:event_count;
 for(unsigned i=0;i<n;i++)out[i]=events[(event_read+i)%128];
 event_read=(event_read+n)%128;event_count-=n;ReleaseSRWLockExclusive(&event_lock);return n;
}
__declspec(dllexport) void TRC_GetCounters(LONG64 *out) {
 if(!out)return;
 out[0]=InterlockedCompareExchange64(&update_count,0,0);
 out[1]=InterlockedCompareExchange64(&target_count,0,0);
 out[2]=InterlockedCompareExchange64(&request_count,0,0);
 out[3]=InterlockedCompareExchange64(&rejected_count,0,0);
}
BOOL WINAPI DllMain(HINSTANCE instance,DWORD reason,LPVOID reserved) {
 (void)instance;(void)reason;(void)reserved;return TRUE;
}
