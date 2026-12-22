#include <assert.h>
#include "ssm2603_zybo.h"
static unsigned time_us, start_us, active, fail_at, calls, regs[128];
static int send(void *ctx,uint8_t addr,const uint8_t *b,unsigned n) {
    (void)ctx;
    assert(addr==26 && n==2);
    if(++calls==fail_at) return -1;
    unsigned r=b[0]>>1, d=((b[0]&1)<<8)|b[1];
    regs[r]=d;
    if(r==6 && (d&16)) start_us=time_us;
    if(r==9 && d) {assert(time_us-start_us>=100000 && (regs[6]&16));active=1;}
    if(r==6 && !(d&16)) assert(active);
    return 0;
}
static void delay(void *ctx,uint32_t us) {(void)ctx;time_us+=us;}
int main(void) {
    SsmBus b={0,send,delay,26};
    unsigned rates[]={8000,12000,16000,24000,32000,48000,96000};
    unsigned codes[]={12,16,20,56,24,0,28};
    for(unsigned i=0;i<7;i++) for(unsigned src=0;src<=2;src++) {
        active=0; calls=0;
        regs[0]=regs[4]=regs[6]=0xffff;
        assert(!ssm_init(&b,rates[i],24,src));
        assert(calls==10);
        assert(regs[8]==codes[i] && regs[7]==10 && regs[5]==8 && active);
        assert(regs[0]==(src==EA_LINE?0x117:0x197));
        assert(regs[4]==(src==EA_MIC?0x14:0x12));
        assert(regs[6]==(src==EA_MIC?0x61:src==EA_LINE?0x62:0x67));
        assert(!(regs[4] & 0x29)); /* boost, bypass, sidetone off */
        assert(!ssm_mute(&b,0) && regs[5]==0);
        assert(!ssm_mute(&b,1) && regs[5]==8);
    }
    assert(ssm_init(&b,44100,16,0)<0 && ssm_init(&b,48000,32,0)<0);
    assert(ssm_volume(&b,128)<0 && ssm_set(&b,128,0)<0 && ssm_set(&b,0,512)<0);
    calls=0;
    assert(ssm_init(&b,48000,24,EA_MIC+1)<0 && calls==0);
    for(unsigned src=0;src<=EA_MIC;src++)
    for(fail_at=1;fail_at<=10;fail_at++) {
        calls=0; active=0;
        assert(ssm_init(&b,48000,16,src)<0 && calls==fail_at);
    }
    calls=active=fail_at=0;
    assert(!ssm_zybo_PrepareLine(&b));
    assert(regs[4]==0x12 && regs[5]==8 && regs[6]==0x62 && regs[0]==0x117);
    unsigned writes=calls;
    for(fail_at=1;fail_at<=writes;fail_at++) {
        calls=active=0;
        assert(ssm_zybo_PrepareLine(&b)<0);
        assert(regs[5]==8 && regs[6]==0x77 && regs[2]==0x100);
    }
    return 0;
}
