module ALU (
  input  [31:0] operand1,
  input  [31:0] operand2,
  input  [3:0] alu_control,
  output reg [31:0] result,
  output reg [0:0] zero_flag,
  output reg [0:0] overflow_flag
);

  always @(*) begin
    // Initialize result and flags
    result = 32'b0;
    zero_flag = 1'b0;
    overflow_flag = 1'b0;

    // Step 1: Decode alu_control to determine operation
    case (alu_control)
      4'b0000: begin  // ADD operation
        result = operand1 + operand2;
        overflow_flag = (operand1[31] == operand2[31]) && (result[31] != operand1[31]);  // Check for overflow
      end

      4'b0001: begin  // SUB operation
        result = operand1 - operand2;
        overflow_flag = (operand1[31] != operand2[31]) && (result[31] != operand1[31]);  // Check for overflow
      end

      4'b0010: begin  // AND operation
        result = operand1 & operand2;
        overflow_flag = 1'b0;  // No overflow for logical operations
      end

      4'b0011: begin  // OR operation
        result = operand1 | operand2;
        overflow_flag = 1'b0;  // No overflow for logical operations
      end

      4'b0100: begin  // XOR operation
        result = operand1 ^ operand2;
        overflow_flag = 1'b0;  // No overflow for logical operations
      end

      4'b0101: begin  // SLL operation (Shift Left Logical)
        result = operand1 << operand2[4:0];  // Use lower 5 bits of operand2 for shift amount
        overflow_flag = 1'b0;  // No overflow for shift operations
      end

      4'b0110: begin  // SRL operation (Shift Right Logical)
        result = operand1 >> operand2[4:0];  // Use lower 5 bits of operand2 for shift amount
        overflow_flag = 1'b0;  // No overflow for shift operations
      end

      4'b0111: begin  // SRA operation (Shift Right Arithmetic)
        result = $signed(operand1) >>> operand2[4:0];  // Use lower 5 bits of operand2 for shift amount
        overflow_flag = 1'b0;  // No overflow for shift operations
      end

      default: begin
        result = 32'b0;  // Default case, result is zero
        overflow_flag = 1'b0;  // No overflow for default case
      end
    endcase

    // Step 6: Set zero_flag if result is zero
    zero_flag = (result == 32'b0) ? 1'b1 : 1'b0;
  end

endmodule
