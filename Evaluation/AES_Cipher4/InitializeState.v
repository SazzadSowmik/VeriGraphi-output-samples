module InitializeState(
    input  wire [127:0] input_data,
    input  wire         clk,
    output reg  [127:0] state
);

always @(posedge clk) begin
    state <= input_data;
end

endmodule
