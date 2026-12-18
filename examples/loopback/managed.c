// SPDX-License-Identifier: Apache-2.0
#include "ea.h"
#include "ssm2603_zybo.h"
#include "ea_zynq.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xiltimer.h"
#include "xil_cache.h"
#include <math.h>
#include <stdlib.h>
#define OUT ((volatile unsigned*)0x41200000)
#define IN ((volatile unsigned*)0x41210000)
#define MEM ((int*)0x10000000)
static const AudioIP ip={0x43c00000};
static XIicPs bus;
static SsmBus codec;
static int fs,ptr,tx[96000][2];
static int s24(unsigned x){return (int)(x<<8)>>8;}
static unsigned seed=7;
static int noise(void){seed=seed*1664525+1013904223;return s24(seed);}
static void waveform(int f,int g,int db){
 double a=8388607*pow(10.,db/20.);
 for(int i=0;i<fs;i++){
   double x=i*6.283185307179586/fs;
   tx[i][0]=f<0?noise():(int)(a*sin(x*f));
   tx[i][1]=g<0?noise():(int)(a*sin(x*g));
   if(f==-2){tx[i][0]=(int)(tx[i][0]*a/8388608);tx[i][1]=(int)(tx[i][1]*a/8388608);}
   if(f==-3)tx[i][0]=tx[i][1]=(int)(a*(sin(x*60)*.8+sin(x*7000)*.2));
   if(f==-4)tx[i][0]=tx[i][1]=(int)(a*(sin(x*19000)+sin(x*20000))*.5);
   if(f==-5){tx[i][0]=(i&1)?8388607:-8388608;tx[i][1]=~tx[i][0];}
   if(f==-6){tx[i][0]=(int)((i&2)?-a:a);tx[i][1]=(int)(a*sin(x*12000));}
 }
}
static unsigned pending;
static int check(void){
 if(!pending)return 0;
 unsigned irq=XIicPs_ReadReg(bus.Config.BaseAddress,XIICPS_ISR_OFFSET);
 if(XIicPs_BusIsBusy(&bus)||!(irq&1)||(irq&0x2ec))return 41;
 pending=0;
 return 0;
}
static int command(unsigned reg,unsigned data){
 if(check())return 42;
 UINTPTR base=bus.Config.BaseAddress;
 unsigned cr=XIicPs_ReadReg(base,XIICPS_CR_OFFSET);
 XIicPs_WriteReg(base,XIICPS_CR_OFFSET,(cr&0xff00)|0x4e);
 XIicPs_WriteReg(base,XIICPS_ISR_OFFSET,0x3ff);
 XIicPs_WriteReg(base,XIICPS_DATA_OFFSET,(reg<<1)|(data>>8));
 XIicPs_WriteReg(base,XIICPS_DATA_OFFSET,data&255);
 XIicPs_WriteReg(base,XIICPS_ADDR_OFFSET,0x1a);
 pending=1;
 return 0;
}
static int capture(int id,int tone,int lo,int hi,int kind){
 // kind 0=analog,1=digital,2=unchanged I2C code,3=idle,4=DACMU,
 // 5=power output only,6=volume under DACMU,7=soft mute
 const int n=14*3617, warm=14400;
 int start=ptr,miss=0,idx=0;
 waveform(tone,tone,-10);
 if(ea_start_managed(ip,48000,24,EA_MINUS_4_DB,1,2))return 30;
 int fixed=kind==1||kind==11;
 unsigned low=ssm_zybo_Gain(95),high=ssm_zybo_Gain(100);
 if((!fixed && ssm_volume(&codec,lo)) || ssm_mute(&codec,0))return 31;
 ea_write(ip,EA_GAIN,fixed?low:20675);
 EaRequest req;
 if(ea_request(ip,EA_OPEN,&req))return 32;
 unsigned toggle=IN[2]&0x80000000,seq=IN[0]>>24;
 unsigned skip=0;
 for(int j=-warm;j<n+1700;){
   if(!((IN[2]^toggle)>>31)){
     toggle^=0x80000000;
     OUT[0]=tx[idx][0]&0xffffff;
     OUT[2]=toggle|0x40000000|(tx[idx][1]&0xffffff);
     if(++idx==fs)idx=0;
   }
   unsigned l=IN[0],h=IN[2];
   if((l>>24)==seq||(((l^h)>>24)&127)){if(++skip>2000000)return 33;continue;}
   skip=0;
   if(j>=0&&((l>>24)-seq)%256!=1)miss++;
   seq=l>>24;
   if(j==-1)ea_write(ip,EA_IRQ_STATUS,15);
   if(j==0 && ea_poll(ip,&req)!=1)return 41;
   if(j==n && ea_request(ip,EA_CLOSE,&req))return 42;
   if(j>=0 && j<n){
     MEM[ptr++]=s24(l); MEM[ptr++]=s24(h);
     if(kind==11 && j%480==0)ea_write(ip,EA_GAIN,ssm_zybo_Gain((j/480+id*37)%101));
     if(j%3617==1800){
       int rise=!(j/3617%2);
       switch(kind){
        case 8: if(command(2,rise?hi:lo))return 52;break;
        case 9: if(command(3,rise?hi:lo))return 53;break;
        case 10: if(command(3,256|(rise?hi:lo)))return 54;break;
        case 0: case 6: if(command(2,256|(rise?hi:lo)))return 34;break;
        case 12: if(ea_poll(ip,&req)!=1 || ea_request(ip,rise?EA_HOLD:EA_OPEN,&req))return 44;break;
         case 1: ea_write(ip,EA_GAIN,rise?high:low);break;
        case 2: if(command(2,256|lo))return 35;break;
        case 4: if(command(5,rise?8:0))return 36;break;
        case 5: if(command(6,rise?0x72:0x62))return 37;break;
        case 7: if(ea_soft_mute(ip,rise))return 38;break;
       }
     }
   }
   ++j;
 }
 if(ea_poll(ip,&req)!=1 || (ea_read(ip,EA_STATUS)&2))return 43;
 unsigned err=ea_read(ip,EA_IRQ_STATUS);
 int rc=check();
 ea_write(ip,EA_CONTROL,EA_MUTE);OUT[2]=0;
 if(ssm_mute(&codec,1))return 39;
 xil_printf("WIN %d %d %d %d %d %d %d %d %d %d\r\n",id,start,n,tone,lo,hi,kind,miss,err,rc);
 return rc||miss||err?40:0;
}
static int measure(void){
 fs=ea_read(ip,EA_RATE);
 if(fs!=48000||ea_read(ip,EA_DEPTH)!=32||ea_configure(ip,fs,24))return 8;
 XIicPs_Config *cfg=XIicPs_LookupConfig(XPAR_XIICPS_0_BASEADDR);
 if(!cfg||XIicPs_CfgInitialize(&bus,cfg,cfg->BaseAddress)||XIicPs_SetSClk(&bus,100000))return 9;
 codec=ea_bus(&bus,0x1a);
 if(ssm_zybo_Prepare(&codec)||ssm_zybo_Enable(&codec))return 10;
 // Enable line ADC only after the production playback sequence.
 if(ssm_set(&codec,6,0x62)||ssm_set(&codec,0,0x117))return 11;
 usleep(150000);
 const int tests[][4]={
 {0,117,121,1},{250,117,121,1},{250,121,121,3},
 {0,117,121,0},{250,117,121,0},{0,117,121,1},
 {0,0,100,11},{0,0,100,11},{0,0,100,11},{0,0,100,11},{0,0,100,11},
 {0,0,100,11},{0,0,100,11},{0,0,100,11},{0,0,100,11},{0,0,100,11},
   {250,121,121,12},{0,121,121,12}};
 for(unsigned k=0;k<sizeof(tests)/sizeof(*tests);k++){
   const int *t=tests[k];
   if(k==5 && ssm_volume(&codec,121))return 12;
   int rc=capture(k,t[0],t[1],t[2],t[3]);
   if(rc)return rc;
 }
 return 0;
}
int main(void){
 int rc=measure();
 ea_write(ip,EA_CONTROL,EA_MUTE);
 OUT[2]=0;
 int m=ssm_mute(&codec,1);
 Xil_DCacheFlush();
 xil_printf("DONE %d %d %d %d\r\n",rc,m,ptr,!!(ea_read(ip,EA_STATUS)&2));
 for(;;){}
}
