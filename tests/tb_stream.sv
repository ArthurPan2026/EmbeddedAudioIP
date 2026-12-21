// SPDX-License-Identifier: CERN-OHL-W-2.0
`timescale 1ns/1ps
// Queue and gain exercise on the same clock. A separate scoreboard checks
// each handoff and the exact Q15 endpoint before any cross-tool comparison.
module tb_stream;
    bit clk, resetn, push, pop;
    bit [47:0] sample;
    wire [47:0] head;
    wire ready, valid;
    wire [7:0] level;
    reg [15:0] target;
    wire [15:0] gain;
    ea_queue #(128) q(clk,resetn,push,pop,sample,head,ready,valid,level);
    ea_envelope env(clk,resetn,1'b1,1'b0,1'b0,1'b0,target,gain);
    always #5 clk = !clk;

    bit [47:0] expected [0:127];
    bit [31:0] state;
    integer seed, count, rd, wr, k, j, accepted, consumed, discarded;
    integer full_replace, backpressure, empty_read, resets, amp;
    initial begin
        if (!$value$plusargs("SEED=%d",seed)) $fatal(1,"missing SEED");
        state = seed;
        accepted = 0; consumed = 0; discarded = 0;
        full_replace = 0; backpressure = 0; empty_read = 0; resets = 0;
        count = 0; rd = 0; wr = 0; target = 0;
        repeat(3) @(negedge clk);
        for (k=0; k<4096; k++) begin
            j = k % 2048;
            state = 32'd1664525 * state + 32'd1013904223;
            resetn = (j != 0);
            // Full with a rejected write, continuous replacement, empty pops,
            // then randomized stalls, and pending data across a reset.
            if (j==0) begin push=0; pop=0; end
            else if (j<140) begin push=1; pop=0; end
            else if (j<400) begin push=1; pop=1; end
            else if (j<540 || (k>=3960)) begin push=0; pop=1; end
            else if (j>=2010) begin push=1; pop=0; end
            else begin push=state[18]; pop=state[29]; end
            case (accepted%8)
                0: sample=48'h7fffff800000;
                1: sample=48'h8000007fffff;
                2: sample=0;
                default: sample={state[23:0],~state[31:8]};
            endcase
            target = (j>0 && j<=768) ? 16'd32768 : 0;
            #1;
            if (level!==count[7:0] || valid!==(count!=0) || ready!==((count<128)||pop))
                $fatal(1,"queue flags at cycle %0d",k+1);
            if (valid && head!==expected[rd]) $fatal(1,"queue order cycle=%0d",k+1);
            $display("SAMPLE2 audio %0d %0d %0d %b %b %b %b %b %b",
                     k/2048,k+1,k+1,{resetn,push,pop,sample,target},valid,head,ready,level,gain);
            if (!resetn) begin
                if (count>0) resets++;
                discarded += count;
                count=0; rd=0; wr=0;
            end else begin
                if (pop && !valid) empty_read++;
                if (push && !ready) backpressure++;
                if (count==128 && pop && push) full_replace++;
                if (pop && valid) begin rd=(rd+1)%128; count--; consumed++; end
                if (push && ready) begin
                    expected[wr]=sample; wr=(wr+1)%128; count++; accepted++;
                end
            end
            @(negedge clk);
            if (j==0) amp=0;
            else if (j<=513) amp=(j-1)*64;
            else if (j<=769) amp=32768;
            else if (j<=1281) amp=32768-(j-769)*64;
            else amp=0;
            if (gain!==amp[15:0]) $fatal(1,"gain cycle=%0d expected=%0d got=%0d",k+1,amp,gain);
        end
        if (!full_replace || !backpressure || !empty_read || resets!=1 ||
            consumed+discarded!=accepted || valid || level!=0) $fatal(1,"inadequate boundaries");
        $display("END2 audio 4096");
        $display("STREAM_PASS accepted=%0d consumed=%0d reset_drops=%0d",accepted,consumed,discarded);
        $finish;
    end
    initial #50000 $fatal(1,"timeout");
endmodule
