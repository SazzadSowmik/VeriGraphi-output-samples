module ControlUnit (
  /* verilator lint_off UNUSEDSIGNAL */
  input  [31:0] instruction,
  input  [31:0] current_pc,
  input  [0:0] branch_taken,
  input  [31:0] jump_target,
  /* verilator lint_on UNUSEDSIGNAL */
  output reg [31:0] next_pc,
  output reg [0:0] write_enable,
  output reg [31:0] return_address
);

  always @(*) begin
    next_pc        = 32'b0;
    return_address = 32'b0;
    write_enable   = 1'b0;

    case (instruction[6:0])
      7'b1101111: begin  // JAL
        next_pc = current_pc + sign_extend(jump_target[11:0]);
        if (instruction[11:7] != 5'b00000) begin  // FIX: any non-zero rd
          return_address = current_pc + 32'b100;
          write_enable   = 1'b1;
        end
      end

      7'b1100111: begin  // JALR
        // BUG-B1 still present (registers[] undriven), but write_enable fixed
        next_pc = (sign_extend(instruction[31:20]) + 32'b0) & 32'hFFFFFFFE;
        if (instruction[11:7] != 5'b00000) begin  // FIX: any non-zero rd
          return_address = current_pc + 32'b100;
          write_enable   = 1'b1;
        end
      end

      7'b1100011: begin  // Branch
        if (branch_taken == 1'b1)
          next_pc = current_pc + sign_extend(jump_target[11:0]);
        else
          next_pc = current_pc + 32'b100;
      end

      default: begin
        next_pc = current_pc + 32'b100;
      end
    endcase
  end

  function [31:0] sign_extend;
    input [11:0] data;
    begin
      sign_extend = { {20{data[11]}}, data };
    end
  endfunction

endmodule
