module FinalHash(
  input  wire        clk,
  input  wire [63:0] combined_result,
  output reg  [31:0] final_mac
);
 
  reg [127:0] hash_function_state;
 
  // FIX: stub functions — replace with real hash implementation when available
  function [127:0] INITIALIZE_H;
    begin
      INITIALIZE_H = 128'h6A09E667BB67AE853C6EF372A54FF53A; // placeholder
    end
  endfunction
 
  function [127:0] PROCESS_H;
    input [127:0] state;
    input [63:0]  input_data;
    begin
      // Identity placeholder: XOR state with zero-extended input
      PROCESS_H = state ^ {64'h0, input_data};
    end
  endfunction
 
  function [31:0] GET_HASH_RESULT;
    input [127:0] state;
    begin
      GET_HASH_RESULT = state[31:0];
    end
  endfunction
 
  always @(posedge clk) begin
    // FIX: blocking assignments (=) so each step sees the updated state
    // immediately within the same clock cycle, eliminating X propagation.
    hash_function_state = INITIALIZE_H();
    hash_function_state = PROCESS_H(hash_function_state, combined_result);
    final_mac          <= GET_HASH_RESULT(hash_function_state);
  end
 
endmodule