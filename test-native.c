#ifdef NDEBUG
#undef NDEBUG
#endif
#include <assert.h>
#include <stdio.h>
#include "native.c"
static unsigned originals,requests,online_checks;
static int networked,nested;
static float expected_delta=0.25f;
static unsigned char module_data[0x60],root_data[0x1e0],state_data[0xd0];
static void fake_original(void *module,float delta) {
 assert(module==module_data);assert(!memcmp(&delta,&expected_delta,sizeof(delta)));originals++;
 if(nested==1){nested=2;update_hook(module,delta);}
}
static void fake_request(void *module,unsigned char whole) {
 assert(module==module_data);assert(whole==0);requests++;
 // Do not mutate the mocked object: this proves the wrapper itself never writes it.
}
static unsigned char fake_online(void *unused) {(void)unused;online_checks++;return (unsigned char)networked;}
static void reset(void) {
 memset(module_data,0,sizeof(module_data));memset(root_data,0,sizeof(root_data));memset(state_data,0,sizeof(state_data));
 originals=requests=online_checks=0;networked=nested=0;in_update=0;
 trc_protection_fault=0;
 event_read=event_count=0;last_flow=last_state=requested_flow=requested_state=0;
 last_module=last_state_address=0;last_elapsed=0;
 image=(unsigned char *)(uintptr_t)0x140000000; // Virtual addresses used only as identity tags.
 original_update=fake_original;request_normal=fake_request;is_online=fake_online;
 *(void **)(module_data+0x10)=root_data;
 *(void **)root_data=image+0x6cb5ba8;root_data[0x10]=1;
 *(void **)(root_data+0x1d8)=state_data;*(void **)state_data=image+0x6cb6638;
 const TrcStateRule *r=0;
 for(size_t i=0;i<sizeof(trc_rules)/sizeof(trc_rules[0]);i++)if(trc_rules[i].button){r=&trc_rules[i];break;}
 assert(r);*(uint32_t *)(root_data+0x14)=r->flow;*(uint32_t *)(state_data+0x40)=r->state;
 *(float *)(state_data+0xb0)=r->minimum;*(float *)(state_data+0xb4)=r->minimum+100;*(float *)(state_data+0xb8)=r->minimum;
 state_data[0xbc]=state_data[0xbd]=1;TRC_SetEnabled(1);
}
static void run(unsigned expected_requests,unsigned expected_originals) {
 unsigned char before[sizeof(module_data)+sizeof(root_data)+sizeof(state_data)];
 memcpy(before,module_data,sizeof(module_data));memcpy(before+sizeof(module_data),root_data,sizeof(root_data));memcpy(before+sizeof(module_data)+sizeof(root_data),state_data,sizeof(state_data));
 update_hook(module_data,expected_delta);assert(requests==expected_requests);assert(originals==expected_originals);
 assert(!memcmp(before,module_data,sizeof(module_data)));assert(!memcmp(before+sizeof(module_data),root_data,sizeof(root_data)));assert(!memcmp(before+sizeof(module_data)+sizeof(root_data),state_data,sizeof(state_data)));
}
int main(void) {
 reset();run(1,1);
 reset();TRC_SetEnabled(0);run(0,1);assert(online_checks==0);
 reset();networked=1;run(0,1);
 reset();*(void **)(module_data+0x10)=0;run(0,1);assert(online_checks==0);
 reset();*(void **)(module_data+0x10)=(void *)1;run(0,1);
 reset();*(void **)(root_data+0x1d8)=(void *)1;run(0,1);
 reset();*(void **)state_data=0;run(0,1);
 reset();*(void **)(module_data+0x18)=state_data;run(0,1);
 reset();module_data[0x5b]=1;run(0,1);
 reset();state_data[0xbd]=0;run(0,1);
 reset();state_data[0xbc]=0;run(0,1);
 reset();*(float *)(state_data+0xb8)=NAN;run(0,1);
 reset();*(uint32_t *)(root_data+0x14)=0;run(0,1);assert(online_checks==0);
 reset();nested=1;run(1,2);assert(in_update==0);
 reset();TRC_SetObserve();run(0,1);assert(online_checks==1);
 TrcEvent batch[2];assert(TRC_ReadEvents(batch,2)==1);assert((batch[0].flags&TRC_EVENT_STATE)!=0);assert(!(batch[0].flags&TRC_EVENT_REQUEST));
 assert(TRC_ReadEvents(batch,2)==0);assert(TRC_ReadEvents(batch,129)==0);
 reset();run(1,1);assert(TRC_ReadEvents(batch,2)==2);assert(batch[1].flags&TRC_EVENT_REQUEST);
 reset();TRC_SetObserve();run(0,1);assert(TRC_ReadEvents(batch,2)==1);
 uint32_t saved_flow=*(uint32_t *)(root_data+0x14);
 *(uint32_t *)(root_data+0x14)=0;run(0,2);
 *(uint32_t *)(root_data+0x14)=saved_flow;run(0,3);assert(TRC_ReadEvents(batch,2)==2);
 assert(batch[0].flags&TRC_EVENT_EXIT);assert(batch[1].flags&TRC_EVENT_STATE);
 reset();TRC_SetObserve();*(float *)(state_data+0xb8)=10;run(0,1);assert(TRC_ReadEvents(batch,2)==1);
 *(float *)(state_data+0xb8)=0;run(0,2);assert(TRC_ReadEvents(batch,2)==1);
 run(0,3);assert(TRC_ReadEvents(batch,2)==0);
 reset();*(uint32_t *)(root_data+0x14)=0x6c339c4b;run(0,1);
 assert(TRC_ReadEvents(batch,2)==1);
 assert(batch[0].flags&TRC_EVENT_UNKNOWN_FLOW_STATE);
 assert(!(batch[0].flags&TRC_EVENT_REQUEST));
 reset();trc_protection_fault=1;run(0,1);assert(enabled==0);TRC_SetEnabled(1);assert(enabled==0);
 reset();trc_protection_fault=2;TRC_SetObserve();run(0,1);assert(enabled==0);TRC_SetEnabled(1);assert(enabled==0);
 const float deltas[]={0.0f,-0.0f,1.0f/30.0f,1.0f/60.0f,1.0f/120.0f,1.0f/240.0f,0.001f,1.5f};
 for(unsigned i=0;i<sizeof(deltas)/sizeof(deltas[0]);i++){
  expected_delta=deltas[i];reset();run(1,1);
  reset();nested=1;run(1,2);
 }
 puts("PASS: 21 native-wrapper scenarios plus 16 frame-time preservation cases; protection faults disable skips and prevent re-enabling, original delta passed bit-for-bit, original update called once per invocation, no object/timer writes. Synthetic host only.");
 return 0;
}
