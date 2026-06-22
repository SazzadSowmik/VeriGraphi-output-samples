module XorWithIpad(input wire clk, input wire [31:0] K0, input wire [31:0] ipad, output reg [31:0] padded_key);
  reg [5:0] i; // Loop index

  always @(posedge clk) begin
    // Initialize padded_key to zero
    padded_key <= 32'b0;

    // Perform XOR operation for each byte index
    for (i = 0; i < 32; i = i + 1) begin
      padded_key[i] <= K0[i] ^ ipad[i]; // XOR operation
    end
  end
endmodule