#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include <windows.h>
#include "policy.h"
int main(void) {
 unsigned passed=0;
 for(size_t i=0;i<sizeof(trc_rules)/sizeof(trc_rules[0]);i++) {
  const TrcStateRule *r=&trc_rules[i];
  TrcSnapshot s={.flow=r->flow,.state=r->state,.elapsed=r->minimum,
   .minimum=r->minimum,.maximum=r->minimum+100,.enabled=1,.offline=1,.active=1,.button=r->button};
  TrcSnapshot original=s;
  assert(trc_decide(&s)==(r->button?TRC_REQUEST_NORMAL_SKIP:TRC_LEAVE_ALONE));
  assert(memcmp(&s,&original,sizeof(s))==0);passed+=2;
  s.offline=0;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.enabled=0;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.transition=1;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.whole_flow_requested=1;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.active=0;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.elapsed=r->minimum-0.01f;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.elapsed=NAN;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.minimum=r->minimum+1; s.elapsed=s.minimum;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.flow=0;assert(trc_decide(&s)==TRC_LEAVE_ALONE);s=original;passed++;
  s.state=0;assert(trc_decide(&s)==TRC_LEAVE_ALONE);passed++;
 }
 HMODULE plugin=LoadLibraryW(L"build/trc_presentation.dll");assert(plugin);
 TrcSnapshot timeout={.flow=0x4efc4c0e,.state=0xc58699f5,.minimum=3,.maximum=25,.elapsed=0,.enabled=1,.offline=1,.active=1,.button=1};
 assert(trc_remove_timeout_presentation_delay(&timeout));passed++;
 timeout.offline=0;assert(!trc_remove_timeout_presentation_delay(&timeout));passed++;
 timeout.offline=1;timeout.elapsed=NAN;assert(!trc_remove_timeout_presentation_delay(&timeout));passed++;
 timeout.elapsed=-1;assert(!trc_remove_timeout_presentation_delay(&timeout));passed++;
 timeout.elapsed=0;timeout.maximum=26;assert(!trc_remove_timeout_presentation_delay(&timeout));passed++;
 timeout.maximum=25;timeout.state=0;assert(!trc_remove_timeout_presentation_delay(&timeout));passed++;
 TrcSnapshot viewing={.flow=0x61704a80,.state=0x86dbf7c5,.minimum=5,.maximum=120,.elapsed=0,.enabled=1,.offline=1,.active=1,.button=1};
 assert(trc_remove_break_presentation_delay(&viewing));passed++;
 viewing.flow=0x6c339c4b;assert(!trc_remove_break_presentation_delay(&viewing));passed++;
 viewing.flow=0x61704a80;viewing.state=0x87b68a4b;assert(!trc_remove_break_presentation_delay(&viewing));passed++;
 viewing.state=0x86dbf7c5;viewing.offline=0;assert(!trc_remove_break_presentation_delay(&viewing));passed++;
 int (*initialize)(void)=(void *)GetProcAddress(plugin,"TRC_Initialize");assert(initialize);
 assert(initialize()==0);passed++; // A non-game executable must never be patched.
 FreeLibrary(plugin);
 printf("PASS: %u policy assertions; non-game initialization rejected. No game runtime test.\n",passed);
 return 0;
}
