// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_audio #(parameter RATE=48000, BITS=24, SLOT=32);
 reg clk=0,refclk=0,resetn=1;
 always #5 clk=!clk;
 always #40.6901 refclk=!refclk;
 reg [7:0] ctl=0;
 wire up,ready,rv,mv,frame,mclk,bclk,ws,recws,sd,unmuted,play,cap;
 wire [47:0] rx,mon;
 reg mr=1,rr=1,send=1;
 wire [3:0] fault;
 reg [3:0] seen=0;
 integer sent=0,received=0,played=0,observed=0,decoded=0,ticks=0;
 function automatic [47:0] vector(input integer n);
   reg [23:0] l,r;
   begin
     l=24'h800001+n*17777; r=24'h7ffffe-n*131;
     vector={r,l};
   end
 endfunction
 function automatic [47:0] clipped(input integer n);
   clipped=vector(n) & (BITS==16 ? 48'hffff00ffff00 : 48'hffffffffffff);
 endfunction
 ea_engine #(0,RATE,BITS,SLOT,16) engine(
    clk,resetn,refclk,ctl,16'h8000,vector(sent),send,ready,
    rx,rv,rr,mon,mv,mr,mclk,bclk,ws,recws,sd,unmuted,sd,frame,up,play,cap,fault,,,,,6'b0,10'b0,1'b0,,,);
 reg [47:0] stalled;
 reg held=0;
 always @(posedge clk) if(up) begin
   if(send && ready) sent<=sent+1;
   if(play) played<=played+1;
   if(mv && mr) begin
     if(observed<20 && mon!==vector(observed)) $fatal(1,"monitor %d %h",observed,mon);
     observed<=observed+1;
   end
   if(held && mon!==stalled) $fatal(1,"stalled monitor");
   held<=mv && !mr;
   stalled<=mon;
   if(rv && rr && received<40) begin
     if(rx!==clipped(received)) $fatal(1,"record %d got %h expected %h",received,rx,clipped(received));
     received<=received+1;
   end
   if(frame) ticks<=ticks+1;
   seen<=seen|fault;
 end
 // Decode pins only, sampling on rising edge. WS of the previous bit
 // identifies the channel of this bit, including the final unpadded LSB.
 integer nbits=0,starts=0;
 reg active=0,old_ws=1;
 reg [2*SLOT-1:0] serial;
 reg [47:0] actual;
 always @(posedge bclk) if(resetn) begin
   if(ws!==recws) $fatal(1,"WS mismatch");
   if(starts>0) begin
     serial={serial[2*SLOT-2:0],sd};
     nbits=nbits+1;
     if(old_ws!==(nbits>SLOT)) $fatal(1,"slot length");
   end
   if(old_ws && !ws) begin
     if(active) begin
       if(nbits!=2*SLOT) $fatal(1,"frame length");
       actual={serial[SLOT-1 -: BITS],{(24-BITS){1'b0}},serial[2*SLOT-1 -: BITS],{(24-BITS){1'b0}}};
       if(decoded<60 && actual!==clipped(decoded)) $fatal(1,"wire %0d got %h expected %h",decoded,actual,clipped(decoded));
       decoded=decoded+1;
     end
     starts=starts+1;
     if(starts==2 && serial!==0) $fatal(1,"startup must be silent");
     if(starts>=2) active=1;
     nbits=0;
   end
   old_ws=ws;
 end
 initial begin
   #1 resetn=0; #110 resetn=1;
   wait(up); @(negedge clk); ctl=11;
   wait(received==20);
   if(seen || !unmuted) $fatal(1,"early fault %b",seen);
   mr=0;
   wait(received==40); rr=0;
   wait(decoded>=63);
   if(seen!=6 || played<61) $fatal(1,"backpressure %b",seen);
   send=0;
   wait(seen[0]); repeat(4) @(posedge clk);
   if(unmuted || seen[3]) $fatal(1,"fault mute");
   resetn=0; #100;
   if(unmuted || up) $fatal(1,"reset");
   $display("PASS rate=%d bits=%d slot=%d decoded=%d",RATE,BITS,SLOT,decoded);
   $finish;
 end
 initial begin
   #10000;
   if(^engine.cfg===1'bx || ^engine.tx_count===1'bx || sent>18)
     $fatal(1,"startup cfg=%b bclk=%b up=%b level=%d ready=%b",engine.cfg,bclk,engine.bup,engine.tx_count,engine.tx_available);
   #20000000 $fatal(1,"timeout %d %d",sent,received);
 end
endmodule
