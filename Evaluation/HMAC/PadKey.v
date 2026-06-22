module PadKey(input wire clk, input wire [63:0] K, input wire [5:0] B, output reg [63:0] K0);
  reg [6:0] length; // To hold the length of K, max 64 bits

  always @(posedge clk) begin
    length <= 64; // Since K is always 64 bits, length is fixed

    if (length < B) begin
      K0 <= K; // Directly assign K without padding
    end else if (length > B) begin
      K0 <= K[63:0]; // Copy the first B bytes of K
    end else begin
      K0 <= K[63:0]; // Directly assign K to K0
    end
  end
endmodule