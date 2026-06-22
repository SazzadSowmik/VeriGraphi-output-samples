module ShiftRows(
    input  wire [127:0] state,
    input  wire         clk,
    output reg  [127:0] state_out
);

reg [127:0] next_state;
integer r, c;
integer idx_dst;
integer idx_src;

always @(*) begin
    next_state = 128'h0;
    for (r = 0; r < 4; r = r + 1) begin
        for (c = 0; c < 4; c = c + 1) begin
            idx_dst = 127 - 8 * (4*c + r);
            idx_src = 127 - 8 * (4*((c + r) % 4) + r);
            next_state[idx_dst -: 8] = state[idx_src -: 8];
        end
    end
end

always @(posedge clk) begin
    state_out <= next_state;
end

endmodule
