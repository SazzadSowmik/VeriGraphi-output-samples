module AddRoundKey(
    input  wire [127:0] state,
    input  wire [127:0] key_schedule,
    input  wire [1:0]   round,
    input  wire         clk,
    output reg  [127:0] state_out
);

always @(posedge clk) begin
    state_out <= state ^ key_schedule;
end

endmodule
