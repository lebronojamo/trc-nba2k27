#pragma once
#include <stddef.h>
#include <math.h>
#include "contract.generated.h"
typedef struct {
 uint32_t flow, state;
 float elapsed, minimum, maximum;
 int enabled, offline, active, button, transition, whole_flow_requested;
} TrcSnapshot;
typedef enum { TRC_LEAVE_ALONE, TRC_REQUEST_NORMAL_SKIP } TrcDecision;
static TrcDecision trc_decide(const TrcSnapshot *s) {
 if (!s || !s->enabled || !s->offline || !s->active || !s->button ||
     s->transition || s->whole_flow_requested || !isfinite(s->elapsed) ||
     !isfinite(s->minimum) || !isfinite(s->maximum) || s->minimum < 0 ||
     s->elapsed < s->minimum || s->maximum < s->minimum) return TRC_LEAVE_ALONE;
 for(size_t i=0;i<sizeof(trc_rules)/sizeof(trc_rules[0]);i++) {
  const TrcStateRule *r=&trc_rules[i];
  if(r->flow==s->flow && r->state==s->state && r->button &&
     fabsf(r->minimum-s->minimum)<0.0001f) return TRC_REQUEST_NORMAL_SKIP;
 }
 return TRC_LEAVE_ALONE;
}
// The paired modern Timeout huddle views and countdown. Both huddle views
// have the same actions/timing and complementary conditions in all three
// stock Timeout sequences. Their native
// IsDone/cleanup methods still own readiness, timeout end and substitutions.
static int trc_remove_timeout_presentation_delay(const TrcSnapshot *s) {
 if(!s || s->flow!=0x4efc4c0eu || !isfinite(s->elapsed) || s->elapsed<0)return 0;
 if(!(((s->state==0xc58699f5u || s->state==0x5d566517u) && s->minimum==3.0f && s->maximum==25.0f) ||
      (s->state==0x707b61e7u && s->minimum==1.0f && s->maximum==90.0f)))return 0;
 TrcSnapshot eligible=*s;
 eligible.elapsed=s->minimum; // Eligibility check only; never change an elapsed clock.
 return trc_decide(&eligible)==TRC_REQUEST_NORMAL_SKIP;
}
// Authored viewing minima only. These states show breakboards, interviews,
// director shots, statistics or highlights. Huddle return, substitutions,
// synchronization, actual shots and all unknown states retain their minima.
static int trc_remove_break_presentation_delay(const TrcSnapshot *s) {
 static const struct {uint32_t state;float minimum,maximum;} viewing[] = {
  {0xd7bbb2c2u,1,5},{0x206f0fc5u,3,30},{0x5e9911e0u,1,90},
  {0x9d83802au,1,90},{0x86dbf7c5u,5,120},{0xa31d71ffu,2,20},
  {0xc8ad76fau,1,30},{0xef66ba4eu,3,60},
  {0x99d4709fu,0.5f,3},{0xe2a78d77u,2,40},
  {0xe276b56eu,2,40},{0x7d9b243au,0.5f,15}
 };
 if(!s || s->flow==0x4efc4c0eu || !isfinite(s->elapsed) || s->elapsed<0)return 0;
 for(size_t i=0;i<sizeof(viewing)/sizeof(viewing[0]);i++){
  if(s->state!=viewing[i].state || s->minimum!=viewing[i].minimum ||
     s->maximum!=viewing[i].maximum)continue;
  TrcSnapshot eligible=*s;eligible.elapsed=s->minimum;
  return trc_decide(&eligible)==TRC_REQUEST_NORMAL_SKIP;
 }
 return 0;
}
