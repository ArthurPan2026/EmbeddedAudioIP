// 48 kHz: L=1 kHz, R=2 kHz. Conservative -24 / -30 dBFS.
module ea_tone(input wire aclk, aresetn,
 output wire [47:0] m_axis_tdata, output wire m_axis_tvalid, input wire m_axis_tready);
 reg [5:0] phase;
 always @(posedge aclk)
   if(!aresetn) phase<=0;
   else if(m_axis_tready) phase<=phase==47 ? 0 : phase+1'b1;
 function [47:0] tone(input [5:0] index);
   case(index)
     0:tone=48'h000000000000;
     1:tone=48'h010908010b51;
     2:tone=48'h020000021210;
     3:tone=48'h02d414030fbc;
     4:tone=48'h0376cf040000;
     5:tone=48'h03dd1c04debe;
     6:tone=48'h04000005a828;
     7:tone=48'h03dd1c0658ca;
     8:tone=48'h0376cf06ed9f;
     9:tone=48'h02d41407641b;
     10:tone=48'h02000007ba37;
     11:tone=48'h01090807ee7b;
     12:tone=48'h000000080000;
     13:tone=48'hfef6f807ee7b;
     14:tone=48'hfe000007ba37;
     15:tone=48'hfd2bec07641b;
     16:tone=48'hfc893106ed9f;
     17:tone=48'hfc22e40658ca;
     18:tone=48'hfc000005a828;
     19:tone=48'hfc22e404debe;
     20:tone=48'hfc8931040000;
     21:tone=48'hfd2bec030fbc;
     22:tone=48'hfe0000021210;
     23:tone=48'hfef6f8010b51;
     24:tone=48'h000000000000;
     25:tone=48'h010908fef4af;
     26:tone=48'h020000fdedf0;
     27:tone=48'h02d414fcf044;
     28:tone=48'h0376cffc0000;
     29:tone=48'h03dd1cfb2142;
     30:tone=48'h040000fa57d8;
     31:tone=48'h03dd1cf9a736;
     32:tone=48'h0376cff91261;
     33:tone=48'h02d414f89be5;
     34:tone=48'h020000f845c9;
     35:tone=48'h010908f81185;
     36:tone=48'h000000f80000;
     37:tone=48'hfef6f8f81185;
     38:tone=48'hfe0000f845c9;
     39:tone=48'hfd2becf89be5;
     40:tone=48'hfc8931f91261;
     41:tone=48'hfc22e4f9a736;
     42:tone=48'hfc0000fa57d8;
     43:tone=48'hfc22e4fb2142;
     44:tone=48'hfc8931fc0000;
     45:tone=48'hfd2becfcf044;
     46:tone=48'hfe0000fdedf0;
     47:tone=48'hfef6f8fef4af;
     default:tone=0;
   endcase
 endfunction
 assign m_axis_tdata=tone(phase);
 assign m_axis_tvalid=aresetn;
endmodule
