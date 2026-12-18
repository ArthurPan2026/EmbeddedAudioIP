// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_managed #(parameter integer RATE=48000,BITS=24,SLOT=32);
 reg clk=0,refclk=0,resetn=1,feed=1,clock_on=1;
 always #5 clk=!clk;
 always #40.69 if(clock_on) refclk=!refclk;
 reg [7:0] ctrl=8'h49;
 reg [15:0] target=20675;
 reg [9:0] cmd=0;
 reg submit=0;
 wire [31:0] status;
 wire [1:0] reason;
 wire [18:0] guard;
 wire tick,pin,valid,mon,up,sd,ws,bclk;
 wire [47:0] tap;
 localparam [47:0] SOURCE=48'h800000400000;
 ea_engine #(0,RATE,BITS,SLOT,32) e(
   .aclk(clk),.aresetn(resetn),.audio_ref_clk(refclk),.control(ctrl),.gain(target),
   .tx_data(SOURCE),.tx_valid(feed),.rx_ready(1'b1),.mon_ready(1'b1),.mon_data(tap),
   .mon_valid(mon),.rx_sdata(1'b0),.sample_ce(tick),.up(up),.tx_sdata(sd),.tx_lrclk(ws),
   .bclk(bclk),.codec_muten(pin),.guard_state(guard),.out_cfg(6'd9),
   .out_cmd(cmd),.out_submit(submit),.out_valid(valid),.out_status(status),.out_fault(reason));
 integer frames=0,zeros=0,heard=0,muted_at=0;
 reg [2*SLOT-1:0] bits=0;
 reg prev=1;
 // Reconstruct I2S from pins, counting the last bit at the WS boundary.
 always @(posedge bclk) begin
   bits={bits[2*SLOT-2:0],sd};
   if(prev && !ws) begin
     frames=frames+1;
     if(bits==0) zeros=zeros+1;
     else begin
       // A stopped bit clock can strand part of the last word. On
       // restart P18 must remain inhibited while the shifter drains.
       if(!pin && !reason) $fatal(1,"data before pin %h %h %h",bits,status,guard);
       if(!reason && (!bits[SLOT-1] || bits[2*SLOT-1])) $fatal(1,"channel");
       heard=heard+1; zeros=0;
     end
   end
   prev=ws;
 end
 always @(negedge pin) muted_at=frames;
 always @(posedge clk) if(up && reason && pin) $fatal(1,"fault reopened pin");
 always @(posedge clk) if(up && mon && tap!==SOURCE) $fatal(1,"monitor");
 task send(input [9:0] c);
 begin
   @(negedge clk); cmd=c; submit=1; #1;
   if(!valid) $fatal(1,"reject %h state %h",cmd,status);
   @(negedge clk); submit=0;
 end endtask
 initial begin
   #2 resetn=0;#120 resetn=1;wait(up);
   repeat(9) @(posedge tick);
   if(pin || heard) $fatal(1,"unlicensed");
   send(5); wait(status[15:8]==1);
   repeat(520) @(posedge tick);
   if(!pin || !heard || guard[15:0]!=20675) $fatal(1,"ramp");
   target=734;repeat(520) @(posedge tick);
   target=823;repeat(100) @(posedge tick);
   if(guard[15:0]<=734 || guard[15:0]>=823) $fatal(1,"small step");
   target=734;repeat(260) @(posedge tick);
   if(guard[15:0]!=734) $fatal(1,"reverse");
   send(10);wait(status[15:8]==2);
   if(!pin || zeros<2 || !status[4]) $fatal(1,"hold %d",zeros);
   send(13);wait(status[15:8]==3);repeat(50) @(posedge tick);
   send(19);wait(status[15:8]==4);
   if(pin || zeros<2 || frames-muted_at<RATE/100) $fatal(1,"settle");
   send(21);wait(status[15:8]==5);repeat(100) @(posedge tick);
   feed=0;repeat(50) @(posedge tick);
   if(pin || guard[15:0]) $fatal(1,"starved");
   feed=1;repeat(40+RATE/500) @(posedge tick);
   if(!pin) $fatal(1,"no recovery");
   clock_on=0;#700000;
   if(pin || reason!=2) $fatal(1,"missing clock");
   clock_on=1;repeat(10) @(posedge tick);
   if(pin || status[2:0]!=7 || zeros<2) $fatal(1,"fault not contained");
   resetn=0;#300;resetn=1;repeat(12) @(posedge tick);
   if(pin || reason || status[15:8]) $fatal(1,"stale tag");
   $display("MANAGED_PASS %d %d %d",RATE,BITS,SLOT);$finish;
 end
 initial #600000000 $fatal(1,"timeout %h",status);
endmodule
