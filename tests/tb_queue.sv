// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
module tb_queue #(parameter integer D=128);
 reg clk=0,rst=0,push=0,pop=0;
 always #5 clk=~clk;
 reg [47:0] data;
 wire [47:0] head;
 wire ready,valid;
 wire [$clog2(D):0] level;
 ea_queue #(D) q(clk,rst,push,pop,data,head,ready,valid,level);
 integer n=0,rd=0,wr=0,i;
 task step(input reg p,r);
 begin
   push=p;pop=r;data=wr;#1;
   if(level!==n || valid!==(n!=0)||ready!==((n<D)||r))$fatal(1,"flags %d %d",D,i);
   if(n!=0 && head!==rd)$fatal(1,"order %d %d %d %d",D,i,rd,head);
   if(n!=0&&r) begin n=n-1;rd=rd+1;end
   if(p&&n<D)begin n=n+1;wr=wr+1;end
   @(negedge clk);
 end endtask
 initial begin
   repeat(3) @(negedge clk);rst=1;
   step(1,0);step(1,1);step(0,0);step(0,1);
   repeat(D+2) step(1,0);
   repeat(3*D)step(1,1);
   for(i=0;i<20000;i=i+1)step($urandom,$urandom);
   repeat(D+2)step(0,1);
   step(1,0);rst=0;@(negedge clk);
   if(valid||level)$fatal(1,"reset");
   $display("QUEUE_PASS %d",D);$finish;
 end
endmodule
