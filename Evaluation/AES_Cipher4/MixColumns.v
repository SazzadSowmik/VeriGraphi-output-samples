module MixColumns(
    input  wire [127:0] state,
    input  wire         clk,
    output reg  [127:0] state_out
);

function [7:0] xtime;
    input [7:0] x;
    begin
        xtime = {x[6:0],1'b0} ^ (x[7] ? 8'h1b : 8'h00);
    end
endfunction

function [7:0] mb2;
    input [7:0] x;
    begin
        mb2 = xtime(x);
    end
endfunction

function [7:0] mb3;
    input [7:0] x;
    begin
        mb3 = xtime(x) ^ x;
    end
endfunction

reg [127:0] next_state;
reg [7:0] s0, s1, s2, s3;
integer c;
integer idx0, idx1, idx2, idx3;

always @(*) begin
    next_state = 128'h0;
    for (c = 0; c < 4; c = c + 1) begin
        idx0 = 127 - 8 * (4*c + 0);
        idx1 = 127 - 8 * (4*c + 1);
        idx2 = 127 - 8 * (4*c + 2);
        idx3 = 127 - 8 * (4*c + 3);
        s0 = state[idx0 -: 8];
        s1 = state[idx1 -: 8];
        s2 = state[idx2 -: 8];
        s3 = state[idx3 -: 8];

        next_state[idx0 -: 8] = mb2(s0) ^ mb3(s1) ^ s2      ^ s3;
        next_state[idx1 -: 8] = s0      ^ mb2(s1) ^ mb3(s2) ^ s3;
        next_state[idx2 -: 8] = s0      ^ s1      ^ mb2(s2) ^ mb3(s3);
        next_state[idx3 -: 8] = mb3(s0) ^ s1      ^ s2      ^ mb2(s3);
    end
end

always @(posedge clk) begin
    state_out <= next_state;
end

endmodule
