// SPDX-License-Identifier: Apache-2.0
#include "ea.h"
#include <assert.h>
int main(void){
 uint32_t mem[128]={0}; AudioIP a={(uintptr_t)mem};
 ea_write(a,EA_ID,0x45414950);ea_write(a,EA_ABI,0x10000);
 ea_write(a,EA_RATE,48000);ea_write(a,EA_FORMAT,0x2018);
 ea_write(a,EA_STATUS,1);ea_write(a,EA_CAPS,7);
 assert(ea_start_safe(a,48000,24,EA_UNITY,1));
 ea_write(a,EA_BUILD,0x10000);
 assert(ea_start_safe(a,48000,24,32769,1));
 assert(ea_start_safe(a,96000,24,EA_UNITY,1));
 assert(!ea_start_safe(a,48000,24,EA_MINUS_4_DB,1));
 assert(ea_read(a,EA_CONTROL)==71 && ea_read(a,EA_CEILING)==20675);
 assert(!ea_soft_mute(a,0)&&ea_read(a,EA_CONTROL)==75);
 assert(!ea_soft_mute(a,1)&&!ea_quiet(a));
 AudioMeter m;
 assert(ea_meter_read(a,&m));ea_write(a,EA_BLOCKS,1);
 assert(!ea_meter_read(a,&m)&&m.block==1);
 ea_write(a,EA_GUARD,EA_QUIET);assert(ea_quiet(a));
 EaRequest q;
 assert(ea_start_managed(a,48000,24,20675,0,2));
 ea_write(a,EA_BUILD,0x10001);ea_write(a,EA_CAPS,15);
 assert(!ea_start_managed(a,48000,24,20675,0,2));
 assert(ea_read(a,EA_OUT_CFG)==9 && !ea_read(a,EA_GAIN));
 assert(!ea_request(a,EA_OPEN,&q) && ea_read(a,EA_OUT_CMD)==5);
 assert(!ea_poll(a,&q));ea_write(a,EA_OUT_STATUS,0x143);
 assert(ea_poll(a,&q)==1);
 ea_write(a,EA_EPOCH,1);assert(ea_poll(a,&q)<0);
 ea_write(a,EA_OUT_STATUS,EA_BUSY);assert(ea_request(a,EA_HOLD,&q)<0);
 ea_write(a,EA_OUT_STATUS,0xff43);assert(!ea_request(a,EA_CLOSE,&q) && !q.tag);
 ea_write(a,EA_OUT_STATUS,EA_CLOSED);assert(ea_poll(a,&q)==1);
 ea_write(a,EA_OUT_FAULT,1);assert(ea_poll(a,&q)<0);
 return 0;
}
