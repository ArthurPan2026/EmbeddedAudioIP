`timescale 1ns/1ps
module tb_short;
 reg clk=0,n=0,ce=0;
 always #5 clk=~clk;
 reg [31:0] c=0;
 wire [47:0] data;
 wire v;
 wire [31:0] status;
 short_probe dut(clk,n,32'd3,32'hc0000004,,,data,v,1'b1,48'd0,1'b0,,,ce,c,status);
 task tick;
  begin repeat(2082) @(negedge clk);ce=1;@(negedge clk);ce=0;end
 endtask
 integer nz=0;
 always @(posedge clk) if(n && c[0] && v && data!=0) nz<=nz+1;
 initial begin
  repeat(4) @(negedge clk);n=1;
  if(!v || data!={24'd4,24'd3}) $fatal(1,"bypass");
  c=9; repeat(170) tick();
  repeat(300) @(negedge clk);
  if(nz<20 || status[6:0]!==7'h05 || dut.outputs!=170) $fatal(1,"asrc");
  c=25; repeat(3) tick();repeat(4) @(negedge clk);
  if(status[1:0]!==2) $fatal(1,"timeout");
  c=9;repeat(6) tick();repeat(4) @(negedge clk);
  if(status[1:0]!==3) $fatal(1,"relock");
  c=0;repeat(5) @(negedge clk);
  if(status!==0) $fatal(1,"clear");
  $display("SHORT_PROBE_PASS");$finish;
 end
endmodule
