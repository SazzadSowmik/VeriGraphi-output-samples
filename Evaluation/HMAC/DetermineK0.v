module DetermineK0(input wire clk, input wire [63:0] K, output reg [31:0] K0);
  reg [5:0] length; // To hold the length of K, max 64 bits

  always @(posedge clk) begin
    length <= 64; // Since K is always 64 bits, length is fixed

    if (length < 32) begin
      K0 <= K[31:0]; // Directly assign the first 32 bits of K
    end else if (length > 32) begin
      K0 <= K[31:0]; // Copy the first 32 bits of K
    end else begin
      K0 <= K[31:0]; // Directly assign K to K0
    end
  end
endmodule