module probe(input wire aclk,aresetn,input wire [31:0] dl,dr,
 output wire [31:0] ql,qr,output wire [47:0] dout,output wire vout,input wire rout,
 input wire [47:0] din,input wire vin,output wire rin,mready);
 reg [47:0] sample;
 reg [7:0] seq;
 reg ack;
 assign rin=!dr[29];
 assign mready=!dr[28];
 assign vout=dr[30] && (ack!=dr[31]);
 assign dout={dr[23:0],dl[23:0]};
 assign ql={seq,sample[23:0]};
 assign qr={ack,seq[6:0],sample[47:24]};
 always @(posedge aclk)
 if(!aresetn) begin seq<=0; ack<=0; sample<=0; end
 else begin
   if(vout && rout) ack<=dr[31];
   if(vin && rin) begin seq<=seq+1'b1; sample<=din; end
 end
endmodule
