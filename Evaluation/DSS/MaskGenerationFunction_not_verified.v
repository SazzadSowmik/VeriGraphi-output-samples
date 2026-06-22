module MaskGenerationFunction (
  input  wire [255:0] input_seed,
  input  wire [31:0]  mask_length,
  output reg  [255:0] mask,
  input  wire         clk,
  input  wire         rst
);

  localparam HASH_OUTPUT_LENGTH = 32;  // bytes
  localparam MAX_MASK_BYTES     = 32;  // 256-bit output

  reg [255:0] mask_buf;
  reg [255:0] hash_input;
  reg [255:0] hash_output;

  integer total_bytes;
  integer j;

  function [255:0] HASH_FUNCTION;
    input [255:0] data;
    begin
      HASH_FUNCTION = data;   // same simple placeholder style
    end
  endfunction

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      mask_buf    <= 256'b0;
      hash_input  <= 256'b0;
      hash_output <= 256'b0;
      total_bytes <= 0;
      mask        <= 256'b0;
    end else begin
      mask_buf    = 256'b0;
      total_bytes = 0;

      // one deterministic hash block, enough for a 256-bit output mask
      hash_input  = {input_seed[255:32], 32'd0};
      hash_output = HASH_FUNCTION(hash_input);

      // constant-bound loop for synthesis
      for (j = 0; j < MAX_MASK_BYTES; j = j + 1) begin
        if ((j < mask_length) && (j < HASH_OUTPUT_LENGTH)) begin
          mask_buf[j*8 +: 8] = hash_output[j*8 +: 8];
          total_bytes = total_bytes + 1;
        end
      end

      mask <= mask_buf;
    end
  end

endmodule