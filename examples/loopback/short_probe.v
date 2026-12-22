// SPDX-License-Identifier: CERN-OHL-W-2.0
// Control changes only while TX is stopped, except page selection and reference injection.
module short_probe(input wire aclk,aresetn,input wire [31:0] dl,dr,
 output wire [31:0] ql,qr,output wire [47:0] dout,output wire vout,input wire rout,
 input wire [47:0] din,input wire vin,output wire rin,mready,
 input wire sample_ce,input wire [31:0] control, output reg [31:0] report_out);
 wire [47:0] direct,converted;
 wire dv,cv;
 wire enable=control[0];
 wire run=aresetn && enable;
 probe baseline(aclk,aresetn,dl,dr,ql,qr,direct,dv,rout&&!enable,din,vin,rin,mready);
 assign dout=enable?converted:direct;
 assign vout=enable?cv:dv;
 // Input DDA: one wrap per stereo sample. 32 samples per tone period.
 reg [31:0] phase;
 reg [4:0] index;
 reg pending,blocked;
 reg [23:0] sine;
 always @* begin
    case(index)
      0: sine=24'h000000;
      1: sine=24'h063e2e;
      2: sine=24'h0c3ef1;
      3: sine=24'h11c73b;
      4: sine=24'h16a09e;
      5: sine=24'h1a9b66;
      6: sine=24'h1d906c;
      7: sine=24'h1f6298;
      8: sine=24'h200000;
      9: sine=24'h1f6298;
      10: sine=24'h1d906c;
      11: sine=24'h1a9b66;
      12: sine=24'h16a09e;
      13: sine=24'h11c73b;
      14: sine=24'h0c3ef1;
      15: sine=24'h063e2e;
      16: sine=24'h000000;
      17: sine=24'hf9c1d2;
      18: sine=24'hf3c10f;
      19: sine=24'hee38c5;
      20: sine=24'he95f62;
      21: sine=24'he5649a;
      22: sine=24'he26f94;
      23: sine=24'he09d68;
      24: sine=24'he00000;
      25: sine=24'he09d68;
      26: sine=24'he26f94;
      27: sine=24'he5649a;
      28: sine=24'he95f62;
      29: sine=24'hee38c5;
      30: sine=24'hf3c10f;
      31: sine=24'hf9c1d2;
    endcase
 end
 wire [31:0] step=control[1]?32'd1895975:control[2]?32'd1892186:32'd1894081;
 wire [32:0] next_phase={1'b0,phase}+step;
 wire ready,active,starved,late,clip;
 wire [9:0] level;
 wire [31:0] correction;
 reg [31:0] inputs,outputs,ticks;
 reg [9:0] bottom,top;
 always @(posedge aclk) begin
   if(!run) begin
     phase<=0;index<=0;pending<=0;blocked<=0;inputs<=0;outputs<=0;
     ticks<=0;bottom<=1023;top<=0;
   end else begin
     phase<=next_phase[31:0];
     if(pending && ready) begin index<=index+1'b1;inputs<=inputs+1;pending<=0;end
     if(next_phase[32]) begin
       if(pending&&!ready) blocked<=1;
       pending<=1;
     end
     if(cv&&rout) outputs<=outputs+1;
     if(sample_ce) begin
       ticks<=ticks+1;
       if(active && level<bottom) bottom<=level;
       if(active && level>top) top<=level;
     end
   end
 end
 ea_asrc48 #(.IN_HZ(44100),.TRACK(1)) adapter(aclk,run,sample_ce,
   {sine,sine},pending,ready,converted,cv,rout&&enable,level,active,starved,late,clip,correction);
 reg delayed;
 always @(posedge aclk) delayed<=sample_ce;
 wire injected=(!control[4] && sample_ce)||(control[5] && delayed);
 wire qualified,locked,lost;
 ea_evip_ref reference(aclk,aresetn,control[3],injected,qualified,locked,lost);
 reg [31:0] pulses;
 always @(posedge aclk) begin
   if(!aresetn||!control[3]) pulses<=0;
   else if(qualified) pulses<=pulses+1;
   case(control[10:8])
    1:report_out<=inputs;
    2:report_out<=outputs;
    3:report_out<=ticks;
    4:report_out<=correction;
    5:report_out<=pulses;
    6:report_out<={12'b0,top,bottom};
    7:report_out<=32'hEA120005;
    default:report_out<={6'b0,level,9'b0,blocked,clip,late,starved,active,lost,locked};
   endcase
 end
endmodule
