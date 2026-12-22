#include "ea.h"
#include "ea_zynq.h"
#include "ssm2603_zybo.h"
#include "xil_printf.h"
#include "xparameters.h"
#include "xiltimer.h"
#include "xil_cache.h"
#include <math.h>
#include <stdlib.h>
#ifndef INPUT
#define INPUT EA_LINE
#endif
#ifndef HP
#define HP 118
#endif
#ifndef SOAK
#define SOAK 30
#endif
#define OUT ((volatile unsigned*)0x41200000)
#define IN ((volatile unsigned*)0x41210000)
#define MEM ((int*)0x10000000)
static const AudioIP ip={0x43c00000};
static XIicPs bus;
static SsmBus codec;
static int fs,ptr,depth,tx[96000][2];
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
static int event;
static int run(int f,int g,int db,int hp,int seconds,int mode){
 int digital=mode&EA_LOOP;
 int n=seconds?seconds*fs:fs/2, warm=fs/5, start=ptr;
 int peak=0,peakr=0,miss=0,idx=0,first=0,skip=0,prev[2][96]={0},jump=0;
 AudioStats a={0},b={0};
 int pause=0,sign=1,ctrl=EA_TX|EA_RX|mode;
 waveform(f,g,db);
 if(ea_configure(ip,fs,24)||ssm_volume(&codec,hp)||ssm_mute(&codec,digital))return 1;
#ifdef SWITCH
 if(event==9 && (depth!=32||digital||ea_start_safe(ip,fs,24,EA_MINUS_4_DB,1)))return 28;
#endif
 unsigned toggle=IN[2]&0x80000000,seq=IN[0]>>24;
#ifdef SWITCH
 if(event==9) {
   if(ea_soft_mute(ip,0))return 29;
 } else
#endif
 {
   ea_write(ip,EA_CEILING,f==-6 ? EA_MINUS_4_DB:EA_UNITY);
   ea_write(ip,EA_GAIN,EA_UNITY);
   ea_write(ip,EA_CONTROL,EA_TX|EA_RX|mode);
 }
 XTime t0=0,t1;
 for(int j=-warm;j<n;){
   unsigned h=IN[2];
   if(!pause && !((h^toggle)>>31)){
     toggle^=0x80000000;
     OUT[0]=(sign*tx[idx][0])&0xffffff;
     OUT[2]=toggle|0x40000000|((sign*tx[idx][1])&0xffffff);
     if(++idx==fs)idx=0;
   }
   unsigned l=IN[0];
   if((l>>24)==seq){if(++skip>1000000)return 2;continue;}
   skip=0;
   h=IN[2];
   if(((l^h)>>24)&127)continue;
   if(j>=0 && ((l>>24)-seq)%256!=1)miss++;
   seq=l>>24;
   if(j==-1){
     first=ea_read(ip,EA_IRQ_STATUS);
     ea_write(ip,EA_IRQ_STATUS,15);
     if(ea_snapshot(ip,&a))return 3;
     XTime_GetTime(&t0);
   }
   if(j>=0){
     if(event && j<22400){
       int t=j%2800;
#ifdef SWITCH
       // Continue producing while the ramp runs. At 48 kHz, 600 frames
       // cover a unity fade and pipeline drain. After the sign change
       // another 700 frames flush the 32-frame queue before unmute.
       if(event==9){
          if(t==400 && ea_soft_mute(ip,1))return 30;
          if(t==1000 && !ea_quiet(ip))return 31;
          if(t==1700 && ea_soft_mute(ip,0))return 32;
       } else
#endif
       if(event==1||event==2||event==4||event==6||event==9){
          if(t==400)ea_write(ip,EA_GAIN,0);
          if(t==1700)ea_write(ip,EA_GAIN,32768);
       }
       if(event==3||event==4||event==7){
          if(t==1000)ea_write(ip,EA_CONTROL,ctrl|EA_MUTE);
          if(t==1500)ea_write(ip,EA_CONTROL,ctrl);
       }
       if(event==5||event==6||event>=11){
          const int shallow[]={1,4,8,16,30,32,33,34,35,36,40,64,128,500};
          const int deep[]={8,34,35,128,500,512,600,768,1000,1024,1026,1027,1100,1200};
          int len=event>=11?(depth==1024?deep:shallow)[(event-11)/2]:500;
          int at=event>=11?600:1000;
          if(t==at)pause=1;
          if(t==at+len)pause=0;
       }
       if((event==8||event==9)&&t==1000)sign=-sign;
       if(event==10){
          if(t==1000)ea_write(ip,EA_CONTROL,ctrl&~EA_ALLOW_OUTPUT);
          if(t==1500)ea_write(ip,EA_CONTROL,ctrl);
       }
     }
     int left=s24(l),right=s24(h);
     if(abs(left)>peak)peak=abs(left);
     if(abs(right)>peakr)peakr=abs(right);
     if(j<fs/2){MEM[ptr++]=left;MEM[ptr++]=right;}
     if(seconds){
       int k=j%(fs/1000);
       if(j>=fs/1000 && (abs(left-prev[0][k])>83886||abs(right-prev[1][k])>83886))jump++;
       prev[0][k]=left;prev[1][k]=right;
     }
   }
   j++;
 }
 XTime_GetTime(&t1);
 if(ea_snapshot(ip,&b))return 4;
 unsigned err=ea_read(ip,EA_IRQ_STATUS);
 AudioMeter meter;
 if(ea_meter_read(ip,&meter))return 18;
 if(f==-5 && (meter.peak_l!=8388608||meter.peak_r!=8388608||
     meter.ms_l!=1073709056||meter.ms_r!=1073709056||!meter.rail_frames))return 19;
 ea_write(ip,EA_CONTROL,EA_MUTE);
 OUT[2]=0;
 if(ssm_mute(&codec,1))return 5;
 xil_printf("WIN %d %d %d %d %d %d %d %d %d %d %d %d %u %u %u",start,fs,f,g,db,hp,mode,n,peak,peakr,miss,jump,first,err,(unsigned)((t1-t0)/1000));
 for(int i=0;i<9;i++)xil_printf(" %u",(unsigned)(b.value[i]-a.value[i]));
 xil_printf("\r\n");
 if((event>=11?(err&~1u):err!=(unsigned)(event==5||event==6))||miss||a.epoch!=b.epoch)return 6;
 if((mode&EA_SAFE) && first)return 20;
 if(jump || b.value[0]-a.value[0]!=(unsigned)n || b.value[2]-a.value[2]!=(unsigned)n ||
    b.value[1]-a.value[1]+b.value[3]-a.value[3]!=(unsigned)n)return 21;
 if(!digital && (peak>8000000||peakr>8000000))return 7;
 return 0;
}
// Supply zeros with the codec muted. Vary phase without waiting for a
// frame boundary. The RTL must handle every first serializer load.
static int starts(void){
 for(int trial=0;trial<1000;trial++){
  OUT[2]=0;OUT[0]=0;
  if(ea_configure(ip,fs,24))return 22;
  unsigned t=IN[2]&0x80000000,budget=2000000;
  AudioStats a,b;
  if(ea_snapshot(ip,&a))return 23;
  XTime now,begin;
  unsigned wait=(trial*7919u)%(333333343u/fs);
  XTime_GetTime(&begin);
  do{XTime_GetTime(&now);}while(now-begin<wait);
  ea_write(ip,EA_CONTROL,EA_TX|EA_SAFE|EA_MUTE);
  for(int sent=0;sent<depth+10;sent++){
   while((IN[2]^t)>>31)if(!--budget)return 24;
   t^=0x80000000;OUT[2]=t|0x40000000;
  }
  if(ea_snapshot(ip,&b)||b.value[3]!=a.value[3]||b.value[1]<=a.value[1]||
     ea_read(ip,EA_IRQ_STATUS)||(ea_read(ip,EA_STATUS)&2))return 25;
  ea_write(ip,EA_CONTROL,EA_MUTE);
 }
 OUT[2]=0;
 xil_printf("START_PASS %d %d 1000\r\n",fs,depth);
 return 0;
}
static int faults(void){
 for(int i=0;i<12;i++){
  if(ea_configure(ip,fs,24))return 11;
  unsigned t=IN[2]&0x80000000;
  OUT[0]=0; OUT[2]=0x30000000;
  ea_write(ip,EA_CONTROL,EA_TX|EA_RX|EA_LOOP|EA_SAFE);
  for(int j=0;j<depth+96;j++){
    unsigned budget=100000;
    while((IN[2]^t)>>31)if(!--budget)return 12;
    t^=0x80000000;OUT[2]=t|0x70000000;
  }
  usleep(30000+1000000*depth/fs);
  unsigned e=ea_read(ip,EA_IRQ_STATUS);
  OUT[2]=0;
  ea_write(ip,EA_CONTROL,EA_MUTE);
  if(e!=7){xil_printf("INJECT_FAIL %u\r\n",e);return 13;}
 }
 xil_printf("INJECT 12 mask=7\r\n");
 return 0;
}
#define TRY(a) do{int rc=(a);if(rc)return rc;}while(0)
#ifdef SHORT
#define DIAG ((volatile unsigned*)0x41220000)
static unsigned page(unsigned mode,unsigned which){
 DIAG[0]=mode|(which<<8);
 (void)DIAG[2];
 return DIAG[2];
}
static int reference_test(void){
 if(page(0,7)!=0xea120005 || ea_configure(ip,fs,24))return 40;
 const unsigned modes[]={8,24,8,0,8,40,8,0};
 const unsigned expect[]={1,2,3,0,1,2,3,0};
 for(unsigned i=0;i<8;i++){
  unsigned mode=modes[i];
  page(mode,0);codec.wait_us(codec.arg,500);
  unsigned a=page(mode,5);
  codec.wait_us(codec.arg,1000);
  unsigned b=page(mode,5), flags=page(mode,0)&3;
  xil_printf("REF %d %d %d\r\n",mode,flags,b-a);
  if(flags!=expect[i] || ((flags&1)?(b-a<47||b-a>52):b!=a))return 41+i;
 }
 return 0;
}
static int track(unsigned mode,int ppm){
 unsigned w[6][8];
 AudioStats a,b;
 int offset=ptr;
 if(ea_configure(ip,fs,24)||ssm_volume(&codec,HP)||ssm_mute(&codec,0))return 50;
 ea_write(ip,EA_CEILING,EA_UNITY);
 ea_write(ip,EA_GAIN,EA_UNITY);
 ea_write(ip,EA_CONTROL,EA_TX|EA_RX|EA_ALLOW_OUTPUT|EA_SAFE);
 page(mode,0);
 unsigned seq=IN[0]>>24,skip=0;
 for(int j=-9600;j<240000;){
   unsigned l=IN[0],h=IN[2];
   if((l>>24)==seq || (((l^h)>>24)&127)){if(++skip>1000000)return 51;continue;}
   if(j>=0 && ((l>>24)-seq)%256!=1)return 52;
   seq=l>>24;skip=0;
   if(j>=216000){MEM[ptr++]=s24(l);MEM[ptr++]=s24(h);}
   j++;
   if(j>=0 && j%48000==0){
     for(unsigned k=0;k<8;k++)w[j/48000][k]=page(mode,k);
     if(!j && ea_snapshot(ip,&a))return 53;
   }
 }
 if(ea_snapshot(ip,&b))return 54;
 unsigned err=ea_read(ip,EA_IRQ_STATUS);
 ea_write(ip,EA_CONTROL,EA_MUTE);
 page(0,0);
 if(ssm_mute(&codec,1))return 55;
 for(int i=0;i<6;i++){
   xil_printf("TRACK %d %d %d",ppm,offset,i);
   for(int k=0;k<8;k++)xil_printf(" %d",(int)w[i][k]);
   xil_printf("\r\n");
 }
 xil_printf("CHECK %d %u",ppm,err);
 for(int k=0;k<9;k++)xil_printf(" %u",(unsigned)(b.value[k]-a.value[k]));
 xil_printf("\r\n");
 if(err || a.epoch!=b.epoch)return 56;
 return 0;
}
#endif
#define A(f,g,b,h) TRY(run(f,g,b,h,0,EA_ALLOW_OUTPUT|EA_SAFE))
static int suite(void){
 fs=ea_read(ip,EA_RATE);
 if(ea_read(ip,EA_BUILD)!=0x10001)return 26;
 depth=ea_read(ip,EA_DEPTH);
 if(depth!=32 && depth!=1024)return 27;
 xil_printf("RATE %d INPUT %d\r\n",fs,INPUT);
 if(fs<8000||fs>96000||ea_configure(ip,fs,24))return 8;
 XIicPs_Config *cfg=XIicPs_LookupConfig(XPAR_XIICPS_0_BASEADDR);
 if(!cfg||XIicPs_CfgInitialize(&bus,cfg,cfg->BaseAddress)||XIicPs_SetSClk(&bus,100000))return 9;
 codec=ea_bus(&bus,0x1a);
#ifdef SHORT
 if(fs!=48000 || depth!=32 || INPUT!=EA_LINE)return 39;
#ifdef BIAS_CONTROL
 TRY(ssm_init(&codec,fs,24,INPUT));
#else
 TRY(ssm_zybo_PrepareLine(&codec));
#endif
 TRY(reference_test());
 TRY(run(-1,-1,0,60,0,EA_LOOP|EA_SAFE));
 A(0,0,-60,HP);
 A(1000,0,-12,HP);
 A(0,1000,-12,HP);
 A(1000,2000,-12,HP);
 A(1000,1000,-6,HP);
#ifdef BIAS_CONTROL
 return 0;
#endif
 event=2;
 TRY(run(250,250,-6,HP,0,EA_ALLOW_OUTPUT|EA_SAFE|EA_RAMP));
 event=5;
 TRY(run(250,250,-6,HP,0,EA_ALLOW_OUTPUT|EA_SAFE));
 event=0;
 A(1000,1000,-12,HP);
 TRY(track(9,0));TRY(track(11,1000));TRY(track(13,-1000));
 return 0;
#else
 TRY(ssm_init(&codec,fs,24,INPUT));
#endif
 TRY(starts());
 TRY(faults());
 TRY(run(-1,-1,0,60,0,EA_LOOP|EA_SAFE));
 TRY(run(-5,-5,0,60,0,EA_LOOP|EA_SAFE));
#ifdef SWITCH
 if(fs!=48000 || depth!=32)return 33;
 event=9;
 for(int i=0;i<16;i++)TRY(run(250,250,-6,HP,0,EA_ALLOW_OUTPUT|EA_SAFE));
 xil_printf("SWITCH_PASS 128\r\n");
 return 0;
#endif
#ifdef EDGE
 if(fs!=48000)return 17;
 for(int k=0;k<2;k++){
   for(event=0;event<=10;event++){
    int ramp=event==2||event==4||event==6||event==9;
    xil_printf("EVENT %d %d\r\n",k,event);
    TRY(run(event==7?0:250,event==7?0:250,-6,HP,0,EA_SAFE|(k?EA_ALLOW_OUTPUT:EA_LOOP)|(ramp?EA_RAMP:0)));
   }
 }
 return 0;
#endif
#ifdef GUARD
 if(fs!=48000)return 17;
 for(event=11;event<=38;event++){
    xil_printf("EVENT 1 %d\r\n",event);
    TRY(run(250,250,-6,HP,0,EA_ALLOW_OUTPUT|((event&1)?EA_SAFE:EA_RAMP)));
 }
 return 0;
#endif
 A(0,0,-60,80);
 A(1000,0,-36,80);
 A(0,2000,-36,80);
 A(1000,2000,-24,96);
#ifdef FULL
 int hp=HP;
 A(0,0,-60,hp);
 A(1000,0,-12,hp);
 A(0,1000,-12,hp);
 A(1000,2000,-12,hp);
 A(-2,-2,-12,hp);
 if(fs==48000){
   for(int h=hp-12;h<=hp+2;h+=2)A(1000,1000,-3,h);
   for(int h=hp-12;h<=hp;h+=3)A(1000,1000,-12+hp-h,h);
 }
 for(int b=-84;b<=0;b+=6)A(1000,1000,b,hp);
 int list[]={10,20,30,40,60,80,100,200,500,998,2000,3000,4000,6000,8000,10000,12000,14000,16000,18000,19000,20000,21000,22000,23000,24000,30000,40000,45000};
 for(unsigned i=0;i<sizeof(list)/sizeof(int);i++)if(list[i]<fs/2)A(list[i],list[i],-6,hp);
 if(fs>=24000)A(-3,-3,-6,hp);
 if(fs>=48000)A(-4,-4,-6,hp);
 if(fs==48000){A(-6,12000,-12,111);A(-6,12000,0,111);}
 TRY(run(1000,2000,-6,hp,SOAK,EA_ALLOW_OUTPUT|EA_SAFE));
 A(0,0,-60,hp);
#endif
 return 0;
}
int main(void){
 int rc=suite();
#ifdef SHORT
 DIAG[0]=0;
#endif
 ea_write(ip,EA_CONTROL,EA_MUTE);
 OUT[2]=0;
 int m=codec.write?ssm_mute(&codec,1):-1;
 Xil_DCacheFlush();
 xil_printf("DONE %d %d %d %d\r\n",rc,m,ptr,!!(ea_read(ip,EA_STATUS)&2));
 for(;;){}
}
