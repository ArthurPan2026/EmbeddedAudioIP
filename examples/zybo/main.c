// SPDX-License-Identifier: Apache-2.0
#include "ea.h"
#include "ea_zynq.h"
#include "ssm2603_zybo.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xiltimer.h"
#include "xil_io.h"

static const AudioIP ip={0x43c00000u};
static XIicPs bus;
static int measure(unsigned mode, unsigned seconds) {
    AudioStats a,b;
    ea_write(ip,EA_CONTROL,mode);
    usleep(3000);
    unsigned startup=ea_read(ip,EA_IRQ_STATUS);
    ea_write(ip,EA_IRQ_STATUS,15);
    /* BSP usleep rounds the ticks per microsecond down before multiplying. */
    unsigned ctrl=Xil_In32(XPAR_GLOBAL_TIMER_BASEADDR+8);
    if(!(ctrl&1)) return -4;
    unsigned prescale=1+((ctrl>>8)&255);
    XTime start,now;
    XTime ticks=(XTime)XPAR_CPU_CORE_CLOCK_FREQ_HZ*seconds/(2*prescale);
    if(ea_snapshot(ip,&a)) return -1;
    XTime_GetTime(&start);
    do { XTime_GetTime(&now); } while(now-start<ticks);
    if(ea_snapshot(ip,&b)) return -2;
    if(ctrl!=Xil_In32(XPAR_GLOBAL_TIMER_BASEADDR+8)) return -5;
    xil_printf("[EA] cpu_hz=%u prescale=%u ticks=%u overrun=%u\r\n",
        XPAR_CPU_CORE_CLOCK_FREQ_HZ,prescale,(unsigned)ticks,(unsigned)(now-start-ticks));
    unsigned flags=ea_read(ip,EA_IRQ_STATUS);
    unsigned frames=b.value[0]-a.value[0],tx=b.value[1]-a.value[1],rx=b.value[2]-a.value[2];
    unsigned expected=48000*seconds;
    int ok=a.epoch==b.epoch && frames>=expected-2 &&
           frames<=expected+2 && !flags && !startup &&
           tx+1>=frames && tx<=frames+1 && rx+1>=frames && rx<=frames+1;
    if(mode&EA_LOOP) ok=ok && b.peak_l==524288 && b.peak_r==262144;
    xil_printf("[EA] mode=%u seconds=%u epoch=%u frames=%u tx=%u rx=%u peak_l=%u peak_r=%u startup=%u errors=%u valid=%d\r\n",
        mode,seconds,b.epoch,frames,tx,rx,b.peak_l,b.peak_r,startup,flags,ok);
    return ok ? 0:-3;
}
int main(void) {
    xil_printf("[EA] id=%08x rate=%u fmt=%04x\r\n",ea_read(ip,EA_ID),ea_read(ip,EA_RATE),ea_read(ip,EA_FORMAT));
    if(ea_configure(ip,48000,24)) goto fail;
    if(measure(EA_TX|EA_RX|EA_LOOP,2)) goto fail;
    XIicPs_Config *cfg=XIicPs_LookupConfig(XPAR_XIICPS_0_BASEADDR);
    if(!cfg || XIicPs_CfgInitialize(&bus,cfg,cfg->BaseAddress) || XIicPs_SetSClk(&bus,100000)) goto fail;
    SsmBus codec=ea_bus(&bus,0x1a);
    ea_write(ip,EA_CONTROL,EA_TX|EA_RX|EA_MUTE);
    int status=ssm_zybo_PrepareLine(&codec);
    if (!status) status=ssm_volume(&codec,0x60);
    xil_printf("[EA] SSM2603 init=%d\r\n",status);
    if(status || ea_start_safe(ip,48000,24,EA_MINUS_4_DB,1)) goto fail;
    usleep(3000);
    if(ssm_mute(&codec,0) || ea_soft_mute(ip,0)) goto fail;
    if(measure(EA_TX|EA_RX|EA_ALLOW_OUTPUT|EA_SAFE,10)) goto fail;
    if(ea_soft_mute(ip,1)) goto fail;
    usleep(20000);
    if(!ea_quiet(ip)) goto fail;
    ea_write(ip,EA_CONTROL,EA_TX|EA_RX|EA_MUTE);
    if(ssm_mute(&codec,1)) goto fail;
    xil_printf("[EA] PASS muted=%u\r\n",(ea_read(ip,EA_STATUS)&2)==0);
    for(;;) {}
fail:
    ea_write(ip,EA_CONTROL,EA_MUTE);
    xil_printf("[EA] FAIL status=%x\r\n",ea_read(ip,EA_STATUS));
    for(;;) {}
}
