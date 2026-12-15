// SPDX-License-Identifier: CERN-OHL-W-2.0
module tb_held;
 reg clk=0,rst=0,ce=0;
 always #5 clk=~clk;
 reg signed [15:0] l=0,r=0;
 wire [47:0] out;
 ea_held_pcm #(.START_GUARD(1)) dut(clk,rst,ce,l,r,out);
 wire signed [23:0] a=out[23:0], b=out[47:24];
 integer i,j,period,peak=-8388608,low=8388607,stopband=-8388608,floorval=8388607;
 real t=0;
 initial begin
   repeat(5) @(negedge clk);
   rst=1;
   for(i=0;i<1150;i=i+1) begin
     period=(i%3==2)?2084:2083;
     for(j=0;j<period;j=j+1) begin
       ce=j==0;
       if(i<250) l=(i<72)?16000:0;
       else if(i<700) l=$rtoi(16000*$sin(6.28318530718*1000*t));
       else l=$rtoi(16000*$sin(6.28318530718*30000*t));
       t=t+1.0e-8;
       @(negedge clk);
     end
     if(^out===1'bx || b!==0) $fatal(1,"channel isolation");
     if(i<345 && out!==0) $fatal(1,"isolated onset");
     if(i>500 && i<680 && a>peak) peak=a;
     if(i>500 && i<680 && a<low) low=a;
     if(i>900 && a>stopband) stopband=a;
     if(i>900 && a<floorval) floorval=a;
   end
   $display("held pass=%d..%d stop=%d..%d",low,peak,floorval,stopband);
   peak=(peak-low)/2; stopband=(stopband-floorval)/2;
   if(peak<3050000 || peak>3200000 || stopband>12000) $fatal(1,"filter response");
   rst=0; repeat(5) @(negedge clk);
   if(out!==0) $fatal(1,"reset");
   $display("HELD_PASS");
   $finish;
 end
endmodule
