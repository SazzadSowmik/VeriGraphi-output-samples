module OutputState(
    input  wire [127:0] state,
    input  wire         clk,
    output reg  [127:0] out
);

reg [127:0] next_out;
integer r, c;
integer idx_in;
integer idx_out;

always @(*) begin
    next_out = 128'h0;
    for (r = 0; r < 4; r = r + 1) begin
        for (c = 0; c < 4; c = c + 1) begin
            idx_in  = 127 - 8 * (4*c + r);
            idx_out = 127 - 8 * (4*r + c);
            next_out[idx_out -: 8] = state[idx_in -: 8];
        end
    end
end

always @(posedge clk) begin
    out <= next_out;
end

endmodule
