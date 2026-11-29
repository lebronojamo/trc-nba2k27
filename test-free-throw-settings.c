#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <string.h>
#include <stdio.h>
#include "free-throw-settings.h"
static const unsigned offsets[]={0x964,0xb1e,0x8b8,0xb1d,0x59c,0x5b8};
static const unsigned sizes[]={1,1,4,1,4,4};
static const unsigned desired[]={0,1,0,1,0,0};
static void put(unsigned char *s,unsigned field,unsigned value){memcpy(s+offsets[field],&value,sizes[field]);}
int main(void){
 unsigned char settings[0xb20],original[0xb20],expected[0xb20],replacement[0xb20];
 TrcFreeThrowSettings lease={0};unsigned cases=0;
 for(unsigned mask=0;mask<64;mask++){
  memset(settings,0xa5,sizeof(settings));
  for(unsigned f=0;f<6;f++)put(settings,f,(mask>>f)&1);
  memcpy(original,settings,sizeof(settings));memcpy(expected,settings,sizeof(settings));
  trc_free_throw_settings(&lease,settings,0);assert(!memcmp(settings,original,sizeof(settings)));
  trc_free_throw_settings(&lease,settings,1);
  for(unsigned f=0;f<TRC_PRESENTATION_FIELD_COUNT;f++)put(expected,f,desired[f]);
  assert(!memcmp(settings,expected,sizeof(settings)));
  trc_free_throw_settings(&lease,settings,1);assert(!memcmp(settings,expected,sizeof(settings)));
  trc_free_throw_settings(&lease,settings,0);
  assert(!memcmp(settings,original,sizeof(settings)));assert(!lease.owner);cases++;
 }
 // Each independently changed native/user setting survives restoration;
 // all still-owned values restore and unrelated bytes never change.
 for(unsigned changed=0;changed<6;changed++){
  memset(settings,0x5a,sizeof(settings));
  for(unsigned f=0;f<6;f++)put(settings,f,1-desired[f]);
  memcpy(expected,settings,sizeof(settings));
  trc_free_throw_settings(&lease,settings,1);put(settings,changed,1-desired[changed]);
  trc_free_throw_settings(&lease,settings,0);assert(!memcmp(settings,expected,sizeof(settings)));cases++;
 }
 memset(settings,0,sizeof(settings));trc_free_throw_settings(&lease,settings,1);
 trc_free_throw_settings(&lease,0,0);assert(!lease.owner);cases++;
 memset(replacement,0,sizeof(replacement));lease.owner=(unsigned char *)1;
 trc_free_throw_settings(&lease,replacement,1);assert(lease.owner==replacement);
 trc_free_throw_settings(&lease,replacement,0);assert(replacement[0xb1e]==0 && replacement[0xb1d]==0);cases++;
 for(unsigned field=0;field<TRC_PRESENTATION_FIELD_COUNT;field++){
  memset(settings,0,sizeof(settings));put(settings,field,2);
  memcpy(expected,settings,sizeof(settings));trc_free_throw_settings(&lease,settings,1);
  assert(!lease.owner && !memcmp(settings,expected,sizeof(settings)));cases++;
 }
 printf("PASS: %u presentation preference ownership cases; %u owned fields, unrelated bytes preserved, native/user changes and replaced owners respected. Synthetic only.\n",cases,TRC_PRESENTATION_FIELD_COUNT);
}
