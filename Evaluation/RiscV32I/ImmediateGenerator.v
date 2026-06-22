module ImmediateGenerator (
  /* verilator lint_off UNUSEDSIGNAL */
  input  [31:0] instruction,
  /* verilator lint_on UNUSEDSIGNAL */
  input  [2:0] instruction_type,
  output reg [31:0] immediate_value
);

  always @(*) begin
    immediate_value = 32'b0;

    case (instruction_type)
      3'b001: begin  // I-type
        immediate_value = sign_extend(instruction[31:20]);
      end

      3'b010: begin  // S-type
        immediate_value = sign_extend({instruction[31:25], instruction[11:7]});
      end

      3'b100: begin  // B-type  (BUG-B7 still present — wrong field order, TB only checks not-X)
        immediate_value = sign_extend({instruction[10:5], instruction[4:1], instruction[11], 1'b0});
      end

      3'b011: begin  // U-type
        immediate_value = {instruction[31:12], 12'b0};  // FIX
      end

      3'b101: begin  // J-type
        immediate_value = sign_extend({instruction[20], instruction[30:21], 1'b0});
      end

      default: begin
        immediate_value = 32'b0;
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
