// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_axil;
 reg clk=0,refclk=0,rst=1,aw=0,w=0,ar=0,br=0,rr=0;
 always #5 clk=!clk;
 always #40.69 refclk=!refclk;
 reg [11:0] addr;
 reg [31:0] data;
 reg [3:0] strb;
 wire [31:0] q;
 wire [1:0] resp,rdresp;
 wire bv,rv;
 embedded_audio_ip #(.CLOCK_SOURCE(0)) dut(
  .aclk(clk),.aresetn(rst),.audio_ref_clk(refclk),
  .s_axi_awvalid(aw),.s_axi_awaddr(addr),.s_axi_wdata(data),.s_axi_wstrb(strb),
  .s_axi_wvalid(w),.s_axi_bvalid(bv),.s_axi_bready(br),.s_axi_bresp(resp),
  .s_axi_araddr(addr),.s_axi_arvalid(ar),.s_axi_rvalid(rv),.s_axi_rready(rr),
  .s_axi_rdata(q),.s_axi_rresp(rdresp),.s_axis_pcm_tx_tvalid(1'b0),
  .s_axis_pcm_tx_tdata(48'd0),.m_axis_pcm_rx_tready(1'b1),
  .m_axis_pcm_monitor_tready(1'b1),.rx_sdata(1'b0));
 task write(input integer a,d,s,err);
 begin
   @(negedge clk);addr=a;data=d;strb=s;
   w=d[0];aw=!w; @(negedge clk);aw=!aw;w=!w;@(negedge clk);aw=0;w=0;
   wait(bv); repeat(4) @(negedge clk);
   if(!bv || resp!==err) $fatal(1,"write %h",a);
   br=1;@(negedge clk);br=0;
 end endtask
 task read(input integer a,d,err);
 begin
   @(negedge clk);addr=a;ar=1;@(negedge clk);ar=0;
   wait(rv);repeat(4) @(negedge clk);
   if(!rv || rdresp!==err || q!==d) $fatal(1,"read %h: %h",a,q);
   rr=1;@(negedge clk);rr=0;
 end endtask
 initial begin
   #1 rst=0;#72 rst=1;
   write(0,1,15,2);read(0,'h45414950,0);
   read(8,'h10001,0);read('h3c,32,0);read(12,15,0);
   write('he0,9,1,2);write('he0,9,15,0);read('he0,9,0);
   write('he4,5,15,2);write('he0,0,15,0);
   write('h34,'h5011,15,0);write('h34,8,1,0);read('h34,'h5008,0);
   write('h38,1,15,2);read('hc8,0,0);read('hdc,0,0);
   write('h30,8,1,0);read('h30,'h8008,0);
   write('h30,256,2,0);read('h30,'h108,0);
   read('hfff,0,2);
   write('h10,1,15,0);#100000;
   read('h50,1,0);write('h10,0,15,0);#50000;
   write('h50,1,15,0);read('h50,0,0);
   write('h60,17,15,0);read('h60,17,0);
   if(!dut.snapshot[0] || !dut.snapshot[3]) $fatal(1,"empty snapshot");
   $display("AXI_PASS");$finish;
 end
 initial #300000 $fatal(1,"AXI timeout");
endmodule
