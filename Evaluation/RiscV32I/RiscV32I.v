module RiscV32I (
  input  [31:0] instruction,
  input  [31:0] current_pc,
  input  [0:0] branch_taken,
  input  [31:0] jump_target,
  input  [31:0] data_in,
  input  [31:0] address,
  input  [4:0] rs1,
  input  [4:0] rs2,
  input  [6:0] opcode,
  input  [0:0] load_store,
  input  [1:0] width,
  input  [0:0] exception,
  input  [31:0] performance_counter,
  input  [127:0] vliw_instruction,
  input  [3:0] instruction_count,
  input  [0:0] extension_enable,
  output [31:0] next_pc,
  output [0:0] write_enable,
  output [31:0] return_address,
  output [31:0] data_out,
  output [0:0] exception_out,
  output [31:0] immediate_value,
  output [127:0] execution_results,
  output [7:0] status_flags,
  output [7:0] extension_status
);

  wire [31:0] read_data1;
  wire [31:0] read_data2;
  /* verilator lint_off UNUSEDSIGNAL */
  wire [31:0] pc;
  wire [6:0] opcode_decoded;
  wire [4:0] rd;
  wire [2:0] funct3;
  wire [4:0] rs1_decoded;
  wire [4:0] rs2_decoded;
  wire [31:0] imm;
  /* verilator lint_on UNUSEDSIGNAL */
  wire [2:0] instruction_type;
  wire [31:0] immediate_value_gen;
  wire [31:0] next_pc_control;
  wire [0:0] write_enable_control;
  wire [31:0] return_address_control;
  wire [31:0] data_out_memory;
  wire [0:0] exception_out_memory;
  /* verilator lint_off UNUSEDSIGNAL */
  wire [31:0] next_pc_hint;
  wire [31:0] alu_result;
  wire [31:0] next_pc_extension;
  /* verilator lint_on UNUSEDSIGNAL */
  wire zero_flag_unused;
  wire overflow_flag_unused;
  wire [31:0] perf_counter_out_unused;
  wire [127:0] execution_results_vliw;
  wire [7:0] status_flags_vliw;
  wire [7:0] extension_status_out;

  RegisterFile reg_file (
    .read_addr1(rs1),
    .read_addr2(rs2),
    .write_addr(rd),
    .write_data(data_out_memory),
    .write_enable(write_enable_control),
    .clk(current_pc[0]),
    .read_data1(read_data1),
    .read_data2(read_data2),
    .pc(pc)
  );

  InstructionDecoder instr_decoder (
    .instruction(instruction),
    .opcode(opcode_decoded),
    .rd(rd),
    .funct3(funct3),
    .rs1(rs1_decoded),
    .rs2(rs2_decoded),
    .imm(imm),
    .instruction_type(instruction_type)
  );

  ImmediateGenerator imm_gen (
    .instruction(instruction),
    .instruction_type(instruction_type),
    .immediate_value(immediate_value_gen)
  );

  ALU alu (
    .operand1(read_data1),
    .operand2(read_data2),
    .alu_control(opcode_decoded[3:0]),
    .result(alu_result),
    .zero_flag(zero_flag_unused),
    .overflow_flag(overflow_flag_unused)
  );

  ControlUnit ctrl_unit (
    .instruction(instruction),
    .current_pc(current_pc),
    .branch_taken(branch_taken),
    .jump_target(jump_target),
    .next_pc(next_pc_control),
    .write_enable(write_enable_control),
    .return_address(return_address_control)
  );

  MemoryInterface mem_interface (
    .address(address),
    .data_in(data_in),
    .rs1(rs1),
    .rs2(rs2),
    .opcode(opcode),
    .load_store(load_store),
    .width(width),
    .exception(exception),
    .clk(current_pc[0]),
    .data_out(data_out_memory),
    .exception_out(exception_out_memory)
  );

  HintInstructionHandler hint_handler (
    .instruction(instruction),
    .current_pc(current_pc),
    .performance_counter(performance_counter),
    .next_pc(next_pc_hint),
    .performance_counter_out(perf_counter_out_unused)
  );

  VLIWSupport vliw_support (
    .vliw_instruction(vliw_instruction),
    .instruction_count(instruction_count),
    .clk(current_pc[0]),
    .execution_results(execution_results_vliw),
    .status_flags(status_flags_vliw)
  );

  ExtensionManager ext_manager (
    .instruction(instruction),
    .extension_enable(extension_enable),
    .current_pc(current_pc),
    .next_pc(next_pc_extension),
    .extension_status(extension_status_out)
  );

  assign next_pc = next_pc_control;
  assign write_enable = write_enable_control;
  assign return_address = return_address_control;
  assign data_out = data_out_memory;
  assign exception_out = exception_out_memory;
  assign immediate_value = immediate_value_gen;
  assign execution_results = execution_results_vliw;
  assign status_flags = status_flags_vliw;
  assign extension_status = extension_status_out;

endmodule
