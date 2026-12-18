// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_guard;
 reg clk=0,up=0,run=0,mute=0,tick=0,safe=0;
 always #5 clk=~clk;
 wire [15:0] gain; wire filled,low,quiet;
 reg [15:0] level=0,target=32768;
 ea_guard #(1024) g(clk,up,run,safe,mute,1'b0,tick,1'b0,level,target,gain,filled,low,quiet);
 reg commit=0; reg [47:0] pcm=48'h7fffff800000;
 wire [31:0] blocks,rails,ml,mr;
 wire [23:0] pl,pr;
 ea_meter m(clk,up,commit,pcm,blocks,rails,ml,mr,pl,pr);
 task cycles(input integer n);repeat(n) @(negedge clk);endtask
 integer i;
 initial begin
  cycles(3);up=1;cycles(3);
  if(gain!==32768)$fatal(1,"raw idle");
  safe=1; run=1;level=767;cycles(5);
  if(gain!==0 || filled!==0)$fatal(1,"early start");
  level=768;cycles(2);if(!filled||gain!==0)$fatal(1,"preload");
  tick=1;commit=1;
  for(i=1;i<=512;i=i+1)begin
   cycles(1);if(gain!==64*i)$fatal(1,"fade in %d",i);
  end
  mute=1;cycles(512);commit=0;
  if(gain!==0||quiet)$fatal(1,"drain");
  cycles(3);
  if(!quiet||blocks!==1||rails!==1024||ml!==1073741824||mr!==1073676289||
     pl!==8388608||pr!==8388607)$fatal(1,"meter or mute");
  mute=0;target=20675;cycles(400);
  if(gain!==20675)$fatal(1,"ceiling");
  target=32768;cycles(240);
  for(i=512;i>=1;i=i-1)begin
    level=i;cycles(1);if(i<=4&&gain!==0)$fatal(1,"late fade");
  end
  level=0;cycles(4);if(filled||!quiet)$fatal(1,"empty");
  level=767;cycles(8);if(filled||gain!==0)$fatal(1,"recovery gate");
  level=768;cycles(3);if(!filled||gain!==128)$fatal(1,"recovery ramp");
  repeat(100)begin mute=~mute;cycles(3);end
  up=0;cycles(2);if(gain||filled||blocks||rails)$fatal(1,"reset");
  $display("GUARD_PASS");$finish;
 end
endmodule
