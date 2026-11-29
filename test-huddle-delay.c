#ifdef NDEBUG
#undef NDEBUG
#endif
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>
#include <assert.h>
#include <stdio.h>
#include "huddle-delay.h"
int main(void){
 unsigned char *base=VirtualAlloc(0,0x8000000,MEM_RESERVE,PAGE_NOACCESS);assert(base);
 for(unsigned i=0;i<2;i++){
  void *page=base+(huddle_table_rvas[i]&~0xfffu);assert(VirtualAlloc(page,4096,MEM_COMMIT,PAGE_READWRITE));
  *(LONG64 *)(base+huddle_table_rvas[i])=huddle_table_original[i];
  DWORD old;assert(VirtualProtect(page,4096,PAGE_READONLY,&old));
 }
 set_huddle_delay_tables(base,0);assert(!huddle_tables_owned);
 set_huddle_delay_tables(base,1);assert(huddle_tables_owned==3);
 for(unsigned i=0;i<2;i++){
  MEMORY_BASIC_INFORMATION m;assert(VirtualQuery(base+huddle_table_rvas[i],&m,sizeof(m)));
  assert(m.Protect==PAGE_READONLY);assert(*(LONG64 *)(base+huddle_table_rvas[i])==0);
 }
 set_huddle_delay_tables(base,1);assert(huddle_tables_owned==3);
 set_huddle_delay_tables(base,0);assert(!huddle_tables_owned);
 for(unsigned i=0;i<2;i++)assert(*(LONG64 *)(base+huddle_table_rvas[i])==huddle_table_original[i]);
 // Unknown table prevents activation and rolls back a previously changed pair.
 assert(replace_delay_pair((LONG64 *)(base+huddle_table_rvas[1]),huddle_table_original[1],123));
 set_huddle_delay_tables(base,1);assert(!huddle_tables_owned);
 assert(*(LONG64 *)(base+huddle_table_rvas[0])==huddle_table_original[0]);
 assert(*(LONG64 *)(base+huddle_table_rvas[1])==123);
 assert(replace_delay_pair((LONG64 *)(base+huddle_table_rvas[1]),123,huddle_table_original[1]));
 set_huddle_delay_tables(base,1);assert(huddle_tables_owned==3);
 // Later foreign edits survive disable and abort renewed activation.
 assert(replace_delay_pair((LONG64 *)(base+huddle_table_rvas[0]),0,456));
 set_huddle_delay_tables(base,1);assert(!huddle_tables_owned);
 assert(*(LONG64 *)(base+huddle_table_rvas[0])==456);
 assert(*(LONG64 *)(base+huddle_table_rvas[1])==huddle_table_original[1]);
 set_huddle_delay_tables(base,0);assert(*(LONG64 *)(base+huddle_table_rvas[0])==456);
 for(unsigned i=0;i<2;i++){
  MEMORY_BASIC_INFORMATION m;assert(VirtualQuery(base+huddle_table_rvas[i],&m,sizeof(m)));
  assert(m.Protect==PAGE_READONLY);
 }
 VirtualFree(base,0,MEM_RELEASE);
 puts("PASS: huddle deadline table ownership, repeated mode changes, partial rollback, foreign-change preservation and read-only protection. Synthetic only; runtime return-to-play still requires verification.");
 return 0;
}
