module CombineResults(input wire clk, input wire [31:0] hash_result, input wire [31:0] padded_key_outer, output reg [63:0] final_result);

  always @(posedge clk) begin
    // Initialize final_result to zero
    final_result <= 64'b0;

    // Copy the contents of hash_result into the first 32 bytes of final_result
    final_result[31:0] <= hash_result;

    // Copy the contents of padded_key_outer into the last 32 bytes of final_result
    final_result[63:32] <= padded_key_outer;
  end
endmodule