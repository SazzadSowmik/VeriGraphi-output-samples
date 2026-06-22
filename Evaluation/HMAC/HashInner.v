module HashInner(
  input  wire        clk,
  input  wire [95:0] data,
  output reg  [31:0] hash_result
);
 
  reg [127:0] hash_function_state;
 
  // FIX: stub functions — replace with real hash implementation when available
  function [127:0] INITIALIZE_H;
    begin
      INITIALIZE_H = 128'h6A09E667BB67AE853C6EF372A54FF53A; // SHA-256 H0 constants (placeholder)
    end
  endfunction
 
  function [127:0] PROCESS_H;
    input [127:0] state;
    input [95:0]  input_data;
    begin
      // Identity placeholder: XOR state with zero-extended input
      PROCESS_H = state ^ {32'h0, input_data};
    end
  endfunction
 
  function [31:0] GET_HASH_RESULT;
    input [127:0] state;
    begin
      // Return lower 32 bits of state as the hash result
      GET_HASH_RESULT = state[31:0];
    end
  endfunction
 
  always @(posedge clk) begin
    // FIX: blocking assignments (=) so each step sees the updated state
    // immediately within the same clock cycle, eliminating X propagation.
    // With NBA (<=), GET_HASH_RESULT read the OLD (X) hash_function_state.
    hash_function_state = INITIALIZE_H();
    hash_function_state = PROCESS_H(hash_function_state, data);
    hash_result        <= GET_HASH_RESULT(hash_function_state);
  end
 
endmodule