// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_envelope;
 reg clk=0,up=0,tick=0,low=0,slow=0;
 reg [15:0] goal=0;
 wire [15:0] gain;
 integer volume[0:100]='{0,5,5,6,7,7,7,8,9,10,10,12,13,13,15,16,18,18,21,23,26,26,29,33,37,37,41,46,46,52,58,65,65,73,82,92,92,104,116,116,130,146,164,164,184,207,232,232,260,292,328,328,368,413,413,463,519,583,583,654,734,823,823,924,1036,1036,1163,1305,1464,1464,1642,1843,2068,2068,2320,2603,2603,2920,3277,3677,3677,4125,4629,5193,5193,5827,6538,7336,7336,8231,9235,9235,10362,11626,13045,13045,14637,16423,18427,18427,20675};
 integer i,j,k;
 ea_envelope dut(clk,up,tick,1'b0,low,slow,goal,gain);
 always #1 clk=~clk;
 task ramp(input integer target);
 integer start,delta,n,frame,expected;
 begin
   start=gain;delta=target-start;
   n=slow || delta>16384 || delta< -16384 ? 512 : 256;
   tick=0;goal=target;@(negedge clk);tick=1;
   for(frame=1;frame<=n;frame=frame+1)begin
     @(negedge clk);
     expected=(start*n+delta*frame)/n;
     if(gain!==expected[15:0])$fatal(1,"%d -> %d at %d got %d expected %d",start,target,frame,gain,expected);
   end
 end endtask
 initial begin
   repeat(2)@(negedge clk);up=1;
   for(i=0;i<=100;i=i+1) for(j=0;j<=100;j=j+1)begin
     ramp(volume[i]); ramp(volume[j]);
   end
   slow=1;ramp(32768);ramp(32767);ramp(0);ramp(1);ramp(32768);
   low=1;
   for(k=1;k<=8;k=k+1)begin
     @(negedge clk);
     if(gain!=32768-4096*k)$fatal(1,"brake");
   end
   low=0;ramp(32768);
   $display("ENVELOPE_PASS pairs=10201");
   $finish;
 end
endmodule
