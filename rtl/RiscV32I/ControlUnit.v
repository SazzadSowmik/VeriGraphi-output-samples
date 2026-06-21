module ControlUnit (
  input  [31:0] instruction,
  input  [31:0] current_pc,
  input  [0:0] branch_taken,
  input  [31:0] jump_target,
  output reg [31:0] next_pc,
  output reg [0:0] write_enable,
  output reg [31:0] return_address
);

  reg [31:0] registers [0:31];  // Register file (for JALR instruction)

  always @(*) begin
    // Initialize outputs
    next_pc = 32'b0;
    return_address = 32'b0;
    write_enable = 1'b0;

    // Step 1: Decode the instruction to determine control flow
    case (instruction[6:0])  // Check opcode for jump or branch
      7'b1101111: begin  // JAL instruction
        next_pc = current_pc + sign_extend(jump_target);  // Calculate next_pc
        if (instruction[11:7] == 5'b00001 || instruction[11:7] == 5'b00101) begin  // Check if rd is x1 or x5
          return_address = current_pc + 32'b100;  // Store return address
          write_enable = 1'b1;  // Enable writing the return address
        end
      end

      7'b1100111: begin  // JALR instruction
        next_pc = (sign_extend(instruction[31:20]) + registers[instruction[19:15]]) & 32'b11111111111111111111111111111110;  // Calculate next_pc and clear LSB
        if (instruction[11:7] == 5'b00001 || instruction[11:7] == 5'b00101) begin  // Check if rd is x1 or x5
          return_address = current_pc + 32'b100;  // Store return address
          write_enable = 1'b1;  // Enable writing the return address
        end
      end

      7'b1100011: begin  // Branch instruction
        if (branch_taken == 1'b1) begin
          next_pc = current_pc + sign_extend(jump_target);  // Calculate next_pc using B-immediate
        end else begin
          next_pc = current_pc + 32'b100;  // Continue sequential execution
        end
      end

      default: begin
        next_pc = current_pc + 32'b100;  // Default to sequential execution
      end
    endcase

    // Step 6: Ensure next_pc is aligned to a four-byte boundary
    if (next_pc[1:0] != 2'b00) begin
      // Raise instruction-address-misaligned exception (not implemented in pseudocode)
    end
  end

  function [31:0] sign_extend;
    input [11:0] data;  // Input for sign extension
    begin
      sign_extend = { {20{data[11]}}, data }; // Sign extend 12-bit to 32-bit
    end
  endfunction

endmodule