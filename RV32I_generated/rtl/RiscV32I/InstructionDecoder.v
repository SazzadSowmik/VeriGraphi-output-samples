module InstructionDecoder (
  input  [31:0] instruction,
  output reg [6:0] opcode,
  output reg [4:0] rd,
  output reg [2:0] funct3,
  output reg [4:0] rs1,
  output reg [4:0] rs2,
  output reg [31:0] imm,
  output reg [2:0] instruction_type
);

  always @(*) begin
    // Initialize outputs
    opcode = 7'b0;
    rd = 5'b0;
    funct3 = 3'b0;
    rs1 = 5'b0;
    rs2 = 5'b0;
    imm = 32'b0;
    instruction_type = 3'b000;  // Default to an undefined instruction type

    // Step 1: Extract the opcode
    opcode = instruction[6:0];

    // Step 2: Determine instruction type based on opcode
    case (opcode)
      7'b0110011: begin  // R-type
        instruction_type = 3'b000;
        rd = instruction[11:7];
        rs1 = instruction[19:15];
        rs2 = instruction[24:20];
        funct3 = instruction[14:12];
        imm = 32'b0;  // No immediate for R-type
      end

      7'b0000011: begin  // I-type (Load)
        instruction_type = 3'b001;
        rd = instruction[11:7];
        rs1 = instruction[19:15];
        funct3 = instruction[14:12];
        imm = sign_extend(instruction[31:20]);  // Sign-extend immediate
      end

      7'b0100011: begin  // S-type (Store)
        instruction_type = 3'b010;
        rs1 = instruction[19:15];
        rs2 = instruction[24:20];
        funct3 = instruction[14:12];
        imm = sign_extend({instruction[31:25], instruction[11:7]});  // Pack and sign-extend immediate
      end

      7'b0110111: begin  // U-type (LUI)
        instruction_type = 3'b011;
        rd = instruction[11:7];
        imm = sign_extend(instruction[31:12]);  // Sign-extend immediate
      end

      7'b1100011: begin  // B-type (Branch)
        instruction_type = 3'b100;
        rs1 = instruction[19:15];
        rs2 = instruction[24:20];
        funct3 = instruction[14:12];
        imm = sign_extend({instruction[31], instruction[7], instruction[30:25], instruction[11:8], 1'b0});  // Pack and sign-extend immediate
      end

      7'b1101111: begin  // J-type (JAL)
        instruction_type = 3'b101;
        rd = instruction[11:7];
        imm = sign_extend({instruction[31], instruction[19:12], instruction[20], instruction[30:21], 1'b0});  // Pack and sign-extend immediate
      end

      default: begin
        instruction_type = 3'b111;  // Undefined instruction type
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