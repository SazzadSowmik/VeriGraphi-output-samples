module AppendText(input wire clk, input wire [31:0] padded_key, input wire [63:0] text, output reg [95:0] result);
  integer j; // Loop index

  always @(posedge clk) begin
    // Initialize result to zero
    result <= 96'b0;

    // Copy padded_key into the first 32 bytes of result
    result[31:0] <= padded_key;

    // Append text to result
    for (j = 0; j < 64; j = j + 1) begin
      result[32 + j] <= text[j]; // Copy text into result
    end
  end
endmodule