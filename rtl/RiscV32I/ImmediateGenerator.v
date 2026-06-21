module ImmediateGenerator (
  input  [31:0] instruction,
  input  [2:0] instruction_type,
  output reg [31:0] immediate_value
);

  always @(*) begin
    // Initialize immediate value to zero
    immediate_value = 32'b0;

    // Step 1: Determine the immediate format based on instruction_type
    case (instruction_type)
      3'b001: begin  // I-type
        immediate_value = sign_extend(instruction[31:20]);  // Extract and sign-extend immediate
      end

      3'b010: begin  // S-type
        immediate_value = sign_extend({instruction[31:25], instruction[11:7]});  // Concatenate and sign-extend immediate
      end

      3'b100: begin  // B-type
        immediate_value = sign_extend({instruction[31], instruction[10:5], instruction[4:1], instruction[11], 1'b0});  // Concatenate, shift left by 1, and sign-extend
      end

      3'b011: begin  // U-type
        immediate_value = sign_extend(instruction[31:12] << 12);  // Shift left by 12 and sign-extend
      end

      3'b101: begin  // J-type
        immediate_value = sign_extend({instruction[31], instruction[19:12], instruction[20], instruction[30:21], 1'b0});  // Concatenate, shift left by 1, and sign-extend
      end

      default: begin
        immediate_value = 32'b0;  // Default to zero for undefined instruction types
      end
    endcase
  end

  function [31:0] sign_extend;
    input [11:0] data;  // Input for sign extension
    begin
      sign_extend = { {20{data[11]}}, data }; // Sign extend 12-bit to 32-bit
    end
  endfunction

endmodule