// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_protected #(parameter integer RATE=48000,BITS=24,SLOT=32);
 reg clk=0,refclk=0,rst=1;
 always #5 clk=!clk;
 always #40.69 refclk=!refclk;
 reg [7:0] ctl=0;
 reg [15:0] gain=32768;
 wire up,ready,rv,mv,frame,mclk,bclk,ws,recws,sd,unmuted,play,cap;
 wire [47:0] rx,mon,raw;
 wire [18:0] state;
 wire [3:0] fault;
 wire [15:0] fill;
 integer sent=0,seen=0,limit=11,gaps=0,commits=0;
 wire [47:0] word={24'h800000,24'h400000+sent[23:0]};
 wire signed [23:0] r=rx[47:24];
 reg signed [24:0] prev=0;
 wire signed [24:0] delta=$signed(r)-prev;
 ea_engine #(0,RATE,BITS,SLOT,16,1,1,1,128,256) e(
   clk,rst,refclk,ctl,gain,word,sent<limit,ready,rx,rv,1'b1,mon,mv,1'b1,
   mclk,bclk,ws,recws,sd,unmuted,sd,frame,up,play,cap,fault,fill,,state,raw,6'b0,10'b0,1'b0,,,);
 always @(posedge clk)if(up)begin
   if(ready&&sent<limit)sent<=sent+1;
   if(play)commits<=commits+1;
   if(mv)begin
     if(mon!=={24'h800000,24'h400000+seen[23:0]})$fatal(1,"monitor %d",seen);
     seen<=seen+1;
   end
   if(rv)begin
     if(r>0||delta>2097152||delta< -2097152)$fatal(1,"gain jump %d %d",r,prev);
     if(commits==1 && r!==0)$fatal(1,"first sample");
     prev<=r;
   end
   if(|fault[3:1])$fatal(1,"unexpected fault");
   if(fault[0])gaps<=gaps+1;
 end
 task frames(input integer count);
   repeat(count) @(posedge frame);
 endtask
 initial begin
   #1 rst=0;#110 rst=1;wait(up);frames(3);
   @(negedge clk);ctl=8'h4b;
   frames(8);
   if(fill!==11||commits||unmuted||gaps)$fatal(1,"short clip");
   limit=100000;
   frames(60);
   if(commits<55||!unmuted||gaps||state[15:0]<3000)$fatal(1,"startup");
   ctl=8'h4f;frames(70);
   if(!state[18]||unmuted||gaps||prev!==0)$fatal(1,"mute");
   ctl=8'h4b;frames(28);
   @(negedge clk);limit=sent;
   frames(29);
   if(!gaps||unmuted||state[16]||state[15:0]||prev!==0)$fatal(1,"starvation");
   if(fill || sent!=seen)$fatal(1,"tail not drained");
   limit=sent+11-fill;frames(4);
   if(fill!==11||state[16]||unmuted)$fatal(1,"early restart");
   limit=100000;frames(16);
   if(!unmuted||state[15:0]>1024||seen<170)$fatal(1,"restart");
   rst=0;#300;if(up||unmuted)$fatal(1,"reset");
   $display("SAFE_PASS %d %d %d",RATE,BITS,SLOT);$finish;
 end
 initial #50000000 $fatal(1,"timeout");
endmodule
