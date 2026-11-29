#pragma once
#include "protected-write.h"
// Two dedicated deadline tables read only by huddle exit updater 47134f0.
// Native readiness, timeout accounting, substitution and cleanup paths remain.
// Do not edit shared float constants or any gameplay clock/elapsed field.
static int replace_delay_pair(volatile LONG64 *pair,LONG64 expected,LONG64 replacement){
 return trc_exchange_u64(pair,expected,replacement);
}
static unsigned huddle_tables_owned;
static const uint32_t huddle_table_rvas[]={0x7ea3d70,0x7eef5e8};
static const LONG64 huddle_table_original[]={0x4120000041700000LL,0x4100000041700000LL}; // {15,10}, {15,8}
static void set_huddle_delay_tables(unsigned char *base,int active){
 if(active){
  for(unsigned i=0;i<2;i++){
   volatile LONG64 *p=(volatile LONG64 *)(base+huddle_table_rvas[i]);
   LONG64 current=*p; // Aligned 64-bit read; a locked CAS would write to this read-only page.
   if(huddle_tables_owned&(1u<<i)){
    if(current!=0)goto rollback; // A later foreign change is never overwritten.
   }else{
    if(current!=huddle_table_original[i] || !replace_delay_pair(p,huddle_table_original[i],0))goto rollback;
    huddle_tables_owned|=1u<<i;
   }
  }
  return;
 }
rollback:
 for(unsigned i=0;i<2;i++)if(huddle_tables_owned&(1u<<i)){
  volatile LONG64 *p=(volatile LONG64 *)(base+huddle_table_rvas[i]);
  // CAS preserves any native/foreign replacement, including on rollback.
  if(*p!=0 || replace_delay_pair(p,0,huddle_table_original[i]))huddle_tables_owned&=~(1u<<i);
 }
}
