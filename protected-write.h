#pragma once
// Restore page protection as part of the transaction, not as a best-effort
// operation whose result is ignored. A restoration fault disables skip changes.
static volatile LONG trc_protection_fault;
static int trc_exchange_u64(volatile LONG64 *slot,LONG64 expected,LONG64 replacement){
 DWORD protection,ignored;
 if((uintptr_t)slot%8 || !VirtualProtect((void *)slot,8,PAGE_READWRITE,&protection))return 0;
 LONG64 previous=InterlockedCompareExchange64(slot,replacement,expected);
 if(VirtualProtect((void *)slot,8,protection,&ignored))return previous==expected;
 // The page is still writable after the failed restore. Revert only our own
 // value; preserve a foreign replacement. Never advertise this as success.
 if(previous==expected)InterlockedCompareExchange64(slot,expected,replacement);
 InterlockedExchange(&trc_protection_fault,1);
 if(!VirtualProtect((void *)slot,8,protection,&ignored))InterlockedExchange(&trc_protection_fault,2);
 return 0;
}
