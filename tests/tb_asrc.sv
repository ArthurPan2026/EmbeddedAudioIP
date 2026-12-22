// SPDX-License-Identifier: CERN-OHL-W-2.0
module ea_rate_case #(parameter integer RATE=48000)(input wire clk,output reg done=0);
 localparam integer TAPS=RATE<=48000?64:RATE<=96000?128:256;
 reg rst=0,ce=0,send=0,ready=1;
 wire [47:0] data;
 wire valid,room,active,starved,missed,clipped;
 wire signed [31:0] adjust;
 wire [9:0] fill;
 integer seqno=0,i,k,expected,delta;
 reg signed [23:0] v;
 wire signed [23:0] neg=-v;
 ea_asrc48 #(.IN_HZ(RATE),.TRACK(0)) dut(clk,rst,ce,{neg,v},send,room,
   data,valid,ready,fill,active,starved,missed,clipped,adjust);
 task automatic put(input integer x);
   begin
     v=x;send=1;
     @(negedge clk);
     send=0;
   end
 endtask
 task automatic tick;
   begin
     ce=1; @(negedge clk); ce=0;
     for(k=0;k<580 && valid!==1;k=k+1) @(negedge clk);
     if(valid!==1 || $isunknown(data)) $fatal(1,"invalid output %d",RATE);
   end
 endtask
 reg [47:0] stalled;
 initial begin
   repeat(4) @(negedge clk);rst=1;
   tick();
   if(data!==0 || active || starved) $fatal(1,"prefill");
   @(negedge clk);
   for(i=0;i<400;i=i+1) put(i*4096-500000);
   for(i=0;i<80;i=i+1) begin
     tick();
     expected=(TAPS/2-1)*4096-500000+$rtoi(4096.0*i*RATE/48000.0);
     delta=$signed(data[23:0])-expected;
     if(delta>32 || delta< -32 || $signed(data[47:24]) + $signed(data[23:0]) > 1 ||
        $signed(data[47:24]) + $signed(data[23:0]) < -1 || !active ||
        starved || missed || clipped || adjust!==0)
        $fatal(1,"ramp rate=%d i=%d delta=%d pair=%h fill=%d",RATE,i,delta,data,fill);
     @(negedge clk);
     for(k=0;k<4 && fill<400;k=k+1) begin
       put((400+seqno)*4096-500000);seqno=seqno+1;
     end
   end
   ready=0; tick(); stalled=data;
   ce=1;@(negedge clk);ce=0;repeat(4) @(negedge clk);
   if(!valid || !missed || data!==stalled) $fatal(1,"unstable stall");
   ready=1;@(negedge clk);
   for(i=0;i<600 && active;i=i+1) begin tick(); @(negedge clk); end
   if(!starved || active || data!==0) $fatal(1,"missing starvation");
   while(fill<512) put(120000);
   if(room) $fatal(1,"full input accepted");
   for(i=0;i<410;i=i+1) begin
     tick(); @(negedge clk);
     while(fill<450) put(120000);
   end
   if($signed(data[23:0])!=120000 || $signed(data[47:24])!= -120000)
     $fatal(1,"DC gain %d",RATE);
   ce=1;@(negedge clk);ce=0;repeat(5) @(negedge clk);rst=0;
   repeat(4) @(negedge clk);
   if(valid || active || fill || starved || clipped || missed) $fatal(1,"reset");
   done=1;
 end
endmodule

module tb_asrc;
 reg clk=0;
 always #5 clk=~clk;
 wire [6:0] done;
 ea_rate_case #(32000) a(clk,done[0]);
 ea_rate_case #(44100) b(clk,done[1]);
 ea_rate_case #(48000) c(clk,done[2]);
 ea_rate_case #(88200) d(clk,done[3]);
 ea_rate_case #(96000) e(clk,done[4]);
 ea_rate_case #(176400) f(clk,done[5]);
 ea_rate_case #(192000) g(clk,done[6]);
 reg rst=0,en=0,ce=0;
 wire ref_ce,locked,lost;
 ea_evip_ref #(48000,480000) bridge(clk,rst,en,ce,ref_ce,locked,lost);
 reg [47:0] sample;
 reg send=0,tick=0;
 wire signed [31:0] adj;
 wire [9:0] used;
 wire signed [47:0] y;
 wire valid,starved,clip,late;
 ea_asrc48 servo(clk,rst,tick,sample,send,,y,valid,1'b1,used,,starved,late,clip,adj);
 integer j;
 initial begin
   repeat(4) @(negedge clk);rst=1;en=1;
   repeat(6) begin
     repeat(9) @(negedge clk); ce=1;@(negedge clk);ce=0;
   end
   if(!locked || lost) $fatal(1,"reference lock");
   repeat(18) @(negedge clk);
   if(locked || !lost) $fatal(1,"stale reference");
   repeat(6) begin repeat(9) @(negedge clk);ce=1;@(negedge clk);ce=0;end
   if(!locked || !lost) $fatal(1,"reference recovery");
   send=1;
   for(j=0;j<340;j=j+1) begin
     sample=j<64 ? 48'h7fffff800000 : 48'h8000007fffff;
     @(negedge clk);
   end
   send=0;
   repeat(250) begin tick=1; @(negedge clk);tick=0;repeat(160) @(negedge clk);end
   if(adj<=0 || adj>536870 || starved || late || !clip) $fatal(1,"rate servo or overload %d %b",adj,clip);
   repeat(500) begin tick=1;send=1;@(negedge clk);tick=0;send=0;repeat(160) @(negedge clk);end
   if(adj>=0) $fatal(1,"negative correction");
   wait(&done);
   $display("ASRC_PASS seven rates, FIR, clipping, stalls, restart, servo and EVIP reference");
   $finish;
 end
 initial begin repeat(500000) @(posedge clk); $fatal(1,"timeout"); end
endmodule
