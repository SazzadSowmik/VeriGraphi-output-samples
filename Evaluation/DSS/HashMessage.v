module HashMessage (
  input  wire [255:0] message,
  output reg  [255:0] hash_value,
  input  wire         clk,
  input  wire         rst
);
 
  integer message_length;
 
  // Placeholder hash function — replace with real implementation
  function [255:0] HASH_FUNCTION(input [255:0] input_msg, input integer length);
    begin
      HASH_FUNCTION = input_msg;
    end
  endfunction
 
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      hash_value <= 0;
    end else begin
      message_length <= (message != 0) ? 1 : 0;
 
      // FIX: pass message directly — no intermediate latch needed.
      // Single assignment per path so there is no last-wins conflict.
      if (message_length > 0)
        hash_value <= HASH_FUNCTION(message, message_length);
      else
        hash_value <= 0;
    end
  end
 
endmodule