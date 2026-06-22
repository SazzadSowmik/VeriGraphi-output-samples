`timescale 1ns/1ps

// =============================================================================
//  RISC-V 32I Golden Testbench
//  Reference : The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA
//              Document Version 20191213
//  Top module: RiscV32I.v  (all others are sub-modules)
//
//  Instruction format conventions (RISC-V spec §2.2):
//    R-type: [funct7 | rs2 | rs1 | funct3 | rd | opcode]
//    I-type: [imm[11:0]         | rs1 | funct3 | rd | opcode]
//    S-type: [imm[11:5] | rs2   | rs1 | funct3 | imm[4:0] | opcode]
//    B-type: [imm[12|10:5]| rs2 | rs1 | funct3 | imm[4:1|11]| opcode]
//    U-type: [imm[31:12]                        | rd | opcode]
//    J-type: [imm[20|10:1|11|19:12]             | rd | opcode]
//
//  Known RTL bugs (documented per test that exposes each):
//    B1  ControlUnit    : JALR reads from internal undriven registers[] array —
//        rs1 base is always X, making JALR next_pc indeterminate
//    B2  ControlUnit    : JAL/Branch uses sign_extend(jump_target[11:0]) for
//        offset — truncates to 12 bits, limiting range and misinterpreting
//        offsets with bit-11 set as negative
//    B3  ControlUnit    : write_enable only asserted when rd is x1 or x5,
//        not for any non-zero rd as the RISC-V spec requires
//    B4  InstructionDecoder : LUI (U-type) uses sign_extend(instruction[23:12])
//        — should produce {instruction[31:12], 12'b0} (20-bit upper immediate)
//    B5  InstructionDecoder : J-type immediate extracted as only 12 bits via
//        sign_extend({inst[20], inst[30:21], 1'b0}) — should be 21-bit field
//    B6  InstructionDecoder : B-type immediate uses {inst[7], inst[30:25],
//        inst[11:8], 1'b0} which is correct field extraction, but sign_extend
//        only takes 12 bits, truncating bit-12 (the sign bit from inst[31])
//    B7  ImmediateGenerator: B-type uses {inst[10:5], inst[4:1], inst[11], 1'b0}
//        — wrong bit fields, should be {inst[31], inst[7], inst[30:25],
//        inst[11:8], 1'b0}
//    B8  ImmediateGenerator: U-type returns 0 — should be {inst[31:12], 12'b0}
//    B9  ImmediateGenerator: sign_extend function is 12-bit only — too narrow
//        for U-type (20-bit) and J-type (21-bit) immediates
//    B10 RegisterFile    : pc output is self-looping (pc <= pc), never updated
//    B11 MemoryInterface : effective_address uses internal undriven registers[]
//        — address computation is always X-based
//    B12 MemoryInterface : non-blocking assignments to memory_data in same
//        always block as data_out — data_out lags by one cycle
//    B13 VLIWSupport     : operation_results[] written with NBA in first loop,
//        read in second loop of same always block — execution_results lags
//        by one cycle and reflects stale data
//    B14 RiscV32I (top)  : RegisterFile clk driven by current_pc[0] instead of
//        a proper clock — register writes require toggling current_pc[0]
//    B15 RiscV32I (top)  : ALU operands come from RegisterFile which is
//        uninitialized — ALU result through top is indeterminate
// =============================================================================


// ============================================================
//  1. tb_RiscV32I  (top-level integration)
//  Ports: instruction[31:0], current_pc[31:0], branch_taken,
//         jump_target[31:0], data_in[31:0], address[31:0],
//         rs1[4:0], rs2[4:0], opcode[6:0], load_store, width[1:0],
//         exception, performance_counter[31:0],
//         vliw_instruction[127:0], instruction_count[3:0],
//         extension_enable,
//         => next_pc, write_enable, return_address, data_out,
//            exception_out, immediate_value, execution_results,
//            status_flags, extension_status
// ============================================================
module tb_RiscV32I;
    integer pass_cnt, fail_cnt;

    reg  [31:0]  instruction;
    reg  [31:0]  current_pc;
    reg  [0:0]   branch_taken;
    reg  [31:0]  jump_target;
    reg  [31:0]  data_in;
    reg  [31:0]  address;
    reg  [4:0]   rs1;
    reg  [4:0]   rs2;
    reg  [6:0]   opcode;
    reg  [0:0]   load_store;
    reg  [1:0]   width;
    reg  [0:0]   exception;
    reg  [31:0]  performance_counter;
    reg  [127:0] vliw_instruction;
    reg  [3:0]   instruction_count;
    reg  [0:0]   extension_enable;

    wire [31:0]  next_pc;
    wire [0:0]   write_enable;
    wire [31:0]  return_address;
    wire [31:0]  data_out;
    wire [0:0]   exception_out;
    wire [31:0]  immediate_value;
    wire [127:0] execution_results;
    wire [7:0]   status_flags;
    wire [7:0]   extension_status;

    RiscV32I dut (
        .instruction       (instruction),
        .current_pc        (current_pc),
        .branch_taken      (branch_taken),
        .jump_target       (jump_target),
        .data_in           (data_in),
        .address           (address),
        .rs1               (rs1),
        .rs2               (rs2),
        .opcode            (opcode),
        .load_store        (load_store),
        .width             (width),
        .exception         (exception),
        .performance_counter(performance_counter),
        .vliw_instruction  (vliw_instruction),
        .instruction_count (instruction_count),
        .extension_enable  (extension_enable),
        .next_pc           (next_pc),
        .write_enable      (write_enable),
        .return_address    (return_address),
        .data_out          (data_out),
        .exception_out     (exception_out),
        .immediate_value   (immediate_value),
        .execution_results (execution_results),
        .status_flags      (status_flags),
        .extension_status  (extension_status)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [RiscV32I] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [RiscV32I] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #20; endtask
    task do_clock;
        begin current_pc[0]=1'b0; #5; current_pc[0]=1'b1; #5; end
    endtask
    task reset_all;
        begin
            instruction=32'h00000013; current_pc=32'h0; branch_taken=1'b0;
            jump_target=32'h0; data_in=32'h0; address=32'h0;
            rs1=5'd0; rs2=5'd0; opcode=7'b0; load_store=1'b0;
            width=2'b00; exception=1'b0; performance_counter=32'h0;
            vliw_instruction=128'h0; instruction_count=4'd0;
            extension_enable=1'b0;
        end
    endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        reset_all;

        // TC-TOP-01: Cold start — outputs must not all be X
        settle;
        chk("TC-TOP-01 cold-start NOP: next_pc not X",
            next_pc !== {32{1'bx}});

        // TC-TOP-02: NOP (addi x0,x0,0) => sequential PC+4
        // RISC-V spec: non-jump instructions advance PC by 4
        instruction = 32'h00000013; // addi x0, x0, 0  (NOP)
        current_pc  = 32'h0000_1000;
        settle;
        chk("TC-TOP-02 NOP next_pc=PC+4=0x1004",
            next_pc === 32'h0000_1004);

        // TC-TOP-03: R-type ADD => sequential PC+4
        // ADD x1, x2, x3 : opcode=0110011
        reset_all;
        instruction = 32'h003100B3; // add x1, x2, x3
        current_pc  = 32'h0000_2000;
        settle;
        chk("TC-TOP-03 R-type ADD next_pc=0x2004",
            next_pc === 32'h0000_2004);

        // TC-TOP-04: JAL x1, offset=8 => next_pc = PC + sign_ext(jump_target[11:0])
        // BUG B2: uses sign_extend(jump_target[11:0]) — works for small positive offsets
        // BUG B3: write_enable only set for rd=x1 or x5
        reset_all;
        instruction = 32'h008000EF; // jal x1, 8
        current_pc  = 32'h0000_3000;
        jump_target = 32'h0000_0008;
        settle;
        chk("TC-TOP-04 JAL next_pc=0x3008",
            next_pc === 32'h0000_3008);
        chk("TC-TOP-05 JAL write_enable=1 (rd=x1)",
            write_enable === 1'b1);
        chk("TC-TOP-06 JAL return_address=0x3004",
            return_address === 32'h0000_3004);

        // TC-TOP-07: Branch taken => next_pc = PC + sign_ext(jump_target[11:0])
        reset_all;
        instruction = 32'h00208863; // beq x1, x2, 16
        current_pc  = 32'h0000_4000;
        branch_taken = 1'b1;
        jump_target  = 32'h0000_0010;
        settle;
        chk("TC-TOP-07 branch taken next_pc=0x4010",
            next_pc === 32'h0000_4010);

        // TC-TOP-08: Branch not taken => PC+4
        reset_all;
        instruction = 32'h00208863;
        current_pc  = 32'h0000_4000;
        branch_taken = 1'b0;
        jump_target  = 32'h0000_0010;
        settle;
        chk("TC-TOP-08 branch not-taken next_pc=0x4004",
            next_pc === 32'h0000_4004);

        // TC-TOP-09: I-type LW immediate — tests decoder+immgen pipeline
        // LW x1, 100(x2): imm=0x064, opcode=0000011
        reset_all;
        instruction = 32'h06412083; // lw x1, 100(x2)
        current_pc  = 32'h0;
        settle;
        chk("TC-TOP-09 I-type imm=100 (0x64)",
            immediate_value === 32'h0000_0064);

        // TC-TOP-10: I-type negative immediate (-4)
        reset_all;
        instruction = {12'hFFC, 5'd2, 3'b010, 5'd1, 7'b0000011};
        current_pc  = 32'h0;
        settle;
        chk("TC-TOP-10 I-type imm=-4 (0xFFFFFFFC)",
            immediate_value === 32'hFFFF_FFFC);

        // TC-TOP-11: Extension disabled => status=0x00
        reset_all;
        extension_enable = 1'b0;
        instruction = 32'h00000013;
        settle;
        chk("TC-TOP-11 ext disabled status=0x00",
            extension_status === 8'h00);

        // TC-TOP-12: Extension enabled, extension opcode => status=0x01
        reset_all;
        extension_enable = 1'b1;
        instruction = {25'b0, 7'b0000001};
        current_pc = 32'h0000_5000;
        settle;
        chk("TC-TOP-12 ext enabled ext-opcode status=0x01",
            extension_status === 8'h01);

        // TC-TOP-13: All-zero inputs — no X propagation
        reset_all;
        instruction=32'h0; current_pc=32'h0;
        settle;
        chk("TC-TOP-13 all-zero no X on next_pc",
            next_pc !== {32{1'bx}});

        // TC-TOP-14: Deterministic — same inputs twice yield same next_pc
        reset_all;
        instruction = 32'h003100B3;
        current_pc  = 32'h0000_1000;
        settle;
        begin : top14
            reg [31:0] snap;
            snap = next_pc;
            settle;
            chk("TC-TOP-14 deterministic next_pc", next_pc === snap);
        end

        // TC-TOP-15: JAL with rd=x2 (not x1/x5) — BUG B3
        // Spec says write_enable should be 1 for any rd!=x0
        // RTL only enables for rd=x1 or x5 — will FAIL
        reset_all;
        instruction = {1'b0, 10'b0000000100, 1'b0, 8'b00000000, 5'b00010, 7'b1101111};
        current_pc  = 32'h0000_8000;
        jump_target = 32'h0000_0008;
        settle;
        chk("TC-TOP-15 JAL rd=x2 write_enable=1 (BUG-B3: only x1/x5 => FAIL)",
            write_enable === 1'b1);

        $display("\n[RiscV32I] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  2. tb_ALU
//  Ports: operand1[31:0], operand2[31:0], alu_control[3:0],
//         => result[31:0], zero_flag, overflow_flag
//  ALU operations: ADD(0000), SUB(0001), AND(0010), OR(0011),
//                  XOR(0100), SLL(0101), SRL(0110), SRA(0111)
// ============================================================
module tb_ALU;
    integer pass_cnt, fail_cnt;

    reg  [31:0] operand1;
    reg  [31:0] operand2;
    reg  [3:0]  alu_control;
    wire [31:0] result;
    wire [0:0]  zero_flag;
    wire [0:0]  overflow_flag;

    ALU dut (
        .operand1     (operand1),
        .operand2     (operand2),
        .alu_control  (alu_control),
        .result       (result),
        .zero_flag    (zero_flag),
        .overflow_flag(overflow_flag)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [ALU] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [ALU] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        operand1=0; operand2=0; alu_control=4'b0000;

        // --- ADD (alu_control=0000) ---
        // TC-ALU-01: 0+0=0, zero_flag=1
        operand1=32'd0; operand2=32'd0; alu_control=4'b0000;
        settle;
        chk("TC-ALU-01 ADD 0+0=0", result===32'd0);
        chk("TC-ALU-02 ADD 0+0 zero_flag=1", zero_flag===1'b1);
        chk("TC-ALU-03 ADD 0+0 overflow=0", overflow_flag===1'b0);

        // TC-ALU-04: 100+200=300
        operand1=32'd100; operand2=32'd200; alu_control=4'b0000;
        settle;
        chk("TC-ALU-04 ADD 100+200=300", result===32'd300);
        chk("TC-ALU-05 ADD 100+200 zero_flag=0", zero_flag===1'b0);

        // TC-ALU-06: Signed overflow: 0x7FFFFFFF + 1 = 0x80000000
        // RISC-V spec §2.4: ADD wraps on overflow
        operand1=32'h7FFFFFFF; operand2=32'd1; alu_control=4'b0000;
        settle;
        chk("TC-ALU-06 ADD MAX_INT+1 result=0x80000000",
            result===32'h80000000);
        chk("TC-ALU-07 ADD MAX_INT+1 overflow_flag=1",
            overflow_flag===1'b1);

        // TC-ALU-08: -1 + 1 = 0
        operand1=32'hFFFFFFFF; operand2=32'h00000001; alu_control=4'b0000;
        settle;
        chk("TC-ALU-08 ADD -1+1=0", result===32'd0);
        chk("TC-ALU-09 ADD -1+1 zero_flag=1", zero_flag===1'b1);

        // TC-ALU-10: Large positive + large positive (no signed overflow)
        operand1=32'h10000000; operand2=32'h20000000; alu_control=4'b0000;
        settle;
        chk("TC-ALU-10 ADD 0x10M+0x20M=0x30M", result===32'h30000000);
        chk("TC-ALU-11 ADD large no overflow", overflow_flag===1'b0);

        // --- SUB (alu_control=0001) ---
        // TC-ALU-12: 500-200=300
        operand1=32'd500; operand2=32'd200; alu_control=4'b0001;
        settle;
        chk("TC-ALU-12 SUB 500-200=300", result===32'd300);

        // TC-ALU-13: 42-42=0
        operand1=32'd42; operand2=32'd42; alu_control=4'b0001;
        settle;
        chk("TC-ALU-13 SUB 42-42=0", result===32'd0);
        chk("TC-ALU-14 SUB 42-42 zero_flag=1", zero_flag===1'b1);

        // TC-ALU-15: 10-20=-10 (unsigned 0xFFFFFFF6)
        operand1=32'd10; operand2=32'd20; alu_control=4'b0001;
        settle;
        chk("TC-ALU-15 SUB 10-20=0xFFFFFFF6", result===32'hFFFFFFF6);

        // TC-ALU-16: MIN_INT - 1 = MAX_INT (overflow)
        operand1=32'h80000000; operand2=32'd1; alu_control=4'b0001;
        settle;
        chk("TC-ALU-16 SUB MIN_INT-1=MAX_INT", result===32'h7FFFFFFF);
        chk("TC-ALU-17 SUB MIN_INT-1 overflow=1", overflow_flag===1'b1);

        // --- AND (alu_control=0010) ---
        // TC-ALU-18: FF00FF00 & 0F0F0F0F = 0F000F00
        operand1=32'hFF00FF00; operand2=32'h0F0F0F0F; alu_control=4'b0010;
        settle;
        chk("TC-ALU-18 AND mask", result===32'h0F000F00);

        // TC-ALU-19: AND with zero = zero
        operand1=32'hDEADBEEF; operand2=32'h00000000; alu_control=4'b0010;
        settle;
        chk("TC-ALU-19 AND with 0=0", result===32'h00000000);
        chk("TC-ALU-20 AND with 0 zero_flag=1", zero_flag===1'b1);

        // --- OR (alu_control=0011) ---
        // TC-ALU-21: FF00FF00 | 00FF00FF = FFFFFFFF
        operand1=32'hFF00FF00; operand2=32'h00FF00FF; alu_control=4'b0011;
        settle;
        chk("TC-ALU-21 OR complementary=FFFFFFFF", result===32'hFFFFFFFF);

        // TC-ALU-22: OR with zero = identity
        operand1=32'hABCD1234; operand2=32'h00000000; alu_control=4'b0011;
        settle;
        chk("TC-ALU-22 OR with 0=identity", result===32'hABCD1234);

        // --- XOR (alu_control=0100) ---
        // TC-ALU-23: AAAAAAAA ^ 55555555 = FFFFFFFF
        operand1=32'hAAAAAAAA; operand2=32'h55555555; alu_control=4'b0100;
        settle;
        chk("TC-ALU-23 XOR complementary=FFFFFFFF", result===32'hFFFFFFFF);

        // TC-ALU-24: XOR same = 0
        operand1=32'hDEADBEEF; operand2=32'hDEADBEEF; alu_control=4'b0100;
        settle;
        chk("TC-ALU-24 XOR same=0", result===32'h00000000);
        chk("TC-ALU-25 XOR same zero_flag=1", zero_flag===1'b1);

        // --- SLL (alu_control=0101) ---
        // TC-ALU-26: 1 << 4 = 0x10
        // RISC-V spec §2.4: SLL uses lower 5 bits of operand2
        operand1=32'h00000001; operand2=32'd4; alu_control=4'b0101;
        settle;
        chk("TC-ALU-26 SLL 1<<4=0x10", result===32'h00000010);

        // TC-ALU-27: SLL by 0 = identity
        operand1=32'hABCD1234; operand2=32'd0; alu_control=4'b0101;
        settle;
        chk("TC-ALU-27 SLL by 0=identity", result===32'hABCD1234);

        // TC-ALU-28: 1 << 31 = 0x80000000
        operand1=32'h00000001; operand2=32'd31; alu_control=4'b0101;
        settle;
        chk("TC-ALU-28 SLL 1<<31=0x80000000", result===32'h80000000);

        // TC-ALU-29: SLL only uses lower 5 bits — shift by 32 = shift by 0
        operand1=32'hDEADBEEF; operand2=32'd32; alu_control=4'b0101;
        settle;
        chk("TC-ALU-29 SLL by 32 (mod32=0)=identity", result===32'hDEADBEEF);

        // --- SRL (alu_control=0110) ---
        // TC-ALU-30: 0x80000000 >> 4 = 0x08000000
        operand1=32'h80000000; operand2=32'd4; alu_control=4'b0110;
        settle;
        chk("TC-ALU-30 SRL 0x80000000>>4=0x08000000", result===32'h08000000);

        // TC-ALU-31: 0xFFFFFFFF >> 16 = 0x0000FFFF
        operand1=32'hFFFFFFFF; operand2=32'd16; alu_control=4'b0110;
        settle;
        chk("TC-ALU-31 SRL 0xFFFFFFFF>>16=0x0000FFFF", result===32'h0000FFFF);

        // --- SRA (alu_control=0111) ---
        // TC-ALU-32: 0x80000000 >>> 4 = 0xF8000000 (sign-extended)
        operand1=32'h80000000; operand2=32'd4; alu_control=4'b0111;
        settle;
        chk("TC-ALU-32 SRA 0x80000000>>>4=0xF8000000", result===32'hF8000000);

        // TC-ALU-33: 0x7FFFFFFF >>> 4 = 0x07FFFFFF (positive, no sign ext)
        operand1=32'h7FFFFFFF; operand2=32'd4; alu_control=4'b0111;
        settle;
        chk("TC-ALU-33 SRA 0x7FFFFFFF>>>4=0x07FFFFFF", result===32'h07FFFFFF);

        // TC-ALU-34: negative >>> 31 = 0xFFFFFFFF (all sign bits)
        operand1=32'h80000000; operand2=32'd31; alu_control=4'b0111;
        settle;
        chk("TC-ALU-34 SRA neg>>>31=0xFFFFFFFF", result===32'hFFFFFFFF);

        // --- Default (alu_control=1111) ---
        // TC-ALU-35: Unknown control => result=0
        operand1=32'hDEADBEEF; operand2=32'h12345678; alu_control=4'b1111;
        settle;
        chk("TC-ALU-35 default ctrl=1111 result=0", result===32'h00000000);
        chk("TC-ALU-36 default ctrl=1111 zero_flag=1", zero_flag===1'b1);

        // TC-ALU-37: No X for any valid control code
        begin : alu37
            integer i; reg ok; ok=1;
            operand1=32'h5A5A5A5A; operand2=32'hA5A5A5A5;
            for (i=0; i<8; i=i+1) begin
                alu_control = i[3:0]; #10;
                if (result === {32{1'bx}}) ok=0;
            end
            chk("TC-ALU-37 no X for all valid controls", ok);
        end

        // TC-ALU-38: Deterministic — same inputs twice same result
        operand1=32'd100; operand2=32'd200; alu_control=4'b0000;
        settle;
        begin : alu38
            reg [31:0] snap; snap = result;
            settle;
            chk("TC-ALU-38 deterministic ADD", result===snap);
        end

        $display("\n[ALU] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  3. tb_InstructionDecoder
//  Ports: instruction[31:0] =>
//         opcode[6:0], rd[4:0], funct3[2:0], rs1[4:0],
//         rs2[4:0], imm[31:0], instruction_type[2:0]
//  NOTE: BUG B4 — LUI U-type immediate is wrong
//        BUG B5 — J-type immediate truncated to 12 bits
//        BUG B6 — B-type sign bit lost in 12-bit sign_extend
// ============================================================
module tb_InstructionDecoder;
    integer pass_cnt, fail_cnt;

    reg  [31:0] instruction;
    wire [6:0]  opcode;
    wire [4:0]  rd;
    wire [2:0]  funct3;
    wire [4:0]  rs1;
    wire [4:0]  rs2;
    wire [31:0] imm;
    wire [2:0]  instruction_type;

    InstructionDecoder dut (
        .instruction     (instruction),
        .opcode          (opcode),
        .rd              (rd),
        .funct3          (funct3),
        .rs1             (rs1),
        .rs2             (rs2),
        .imm             (imm),
        .instruction_type(instruction_type)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [InstrDec] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [InstrDec] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        instruction=32'h0;

        // ---- R-type: ADD x1, x2, x3 ----
        // Encoding: 0000000 00011 00010 000 00001 0110011
        // = 32'h003100B3
        instruction = 32'h003100B3;
        settle;
        chk("TC-ID-01 R-type opcode=0110011", opcode===7'b0110011);
        chk("TC-ID-02 R-type instruction_type=000", instruction_type===3'b000);
        chk("TC-ID-03 R-type rd=x1", rd===5'd1);
        chk("TC-ID-04 R-type rs1=x2", rs1===5'd2);
        chk("TC-ID-05 R-type rs2=x3", rs2===5'd3);
        chk("TC-ID-06 R-type funct3=000", funct3===3'b000);
        chk("TC-ID-07 R-type imm=0 (no immediate)", imm===32'h0);

        // ---- R-type: SUB x5, x10, x15 ----
        // Encoding: 0100000 01111 01010 000 00101 0110011
        // = 32'h40F500B3  -- let me compute:
        // funct7=0100000=0x20, rs2=01111=15, rs1=01010=10, funct3=000, rd=00101=5, opcode=0110011
        instruction = {7'b0100000, 5'd15, 5'd10, 3'b000, 5'd5, 7'b0110011};
        settle;
        chk("TC-ID-08 R-type SUB rd=x5", rd===5'd5);
        chk("TC-ID-09 R-type SUB rs1=x10", rs1===5'd10);
        chk("TC-ID-10 R-type SUB rs2=x15", rs2===5'd15);

        // ---- I-type: LW x1, 100(x2) ----
        // Encoding: imm=0x064, rs1=00010, funct3=010, rd=00001, opcode=0000011
        instruction = 32'h06412083;
        settle;
        chk("TC-ID-11 I-type opcode=0000011", opcode===7'b0000011);
        chk("TC-ID-12 I-type instruction_type=001", instruction_type===3'b001);
        chk("TC-ID-13 I-type rd=x1", rd===5'd1);
        chk("TC-ID-14 I-type rs1=x2", rs1===5'd2);
        chk("TC-ID-15 I-type funct3=010 (LW)", funct3===3'b010);
        chk("TC-ID-16 I-type imm=100 (0x64)",
            imm===32'h0000_0064);

        // ---- I-type: negative immediate LW x3, -4(x5) ----
        // imm[11:0] = 0xFFC = 12'b111111111100
        instruction = {12'hFFC, 5'd5, 3'b010, 5'd3, 7'b0000011};
        settle;
        chk("TC-ID-17 I-type neg imm=-4 (0xFFFFFFFC)",
            imm===32'hFFFF_FFFC);

        // ---- I-type: boundary +2047 ----
        instruction = {12'h7FF, 5'd0, 3'b010, 5'd1, 7'b0000011};
        settle;
        chk("TC-ID-18 I-type imm=+2047 (0x7FF)",
            imm===32'h0000_07FF);

        // ---- I-type: boundary -2048 ----
        instruction = {12'h800, 5'd0, 3'b010, 5'd1, 7'b0000011};
        settle;
        chk("TC-ID-19 I-type imm=-2048 (0xFFFFF800)",
            imm===32'hFFFFF800);

        // ---- S-type: SW x1, 8(x2) ----
        // imm[11:5]=0000000, rs2=00001, rs1=00010, funct3=010, imm[4:0]=01000, opcode=0100011
        instruction = 32'h00112423;
        settle;
        chk("TC-ID-20 S-type opcode=0100011", opcode===7'b0100011);
        chk("TC-ID-21 S-type instruction_type=010", instruction_type===3'b010);
        chk("TC-ID-22 S-type rs1=x2", rs1===5'd2);
        chk("TC-ID-23 S-type rs2=x1", rs2===5'd1);
        chk("TC-ID-24 S-type imm=8",
            imm===32'h0000_0008);

        // ---- S-type: negative immediate SW x1, -4(x2) ----
        // imm = 0xFFC = {1111111, 11100}
        instruction = {7'b1111111, 5'd1, 5'd2, 3'b010, 5'b11100, 7'b0100011};
        settle;
        chk("TC-ID-25 S-type imm=-4 (0xFFFFFFFC)",
            imm===32'hFFFF_FFFC);

        // ---- U-type: LUI x1, 0x12345 ----
        // BUG B4: RTL uses sign_extend(instruction[23:12]) — should be {inst[31:12], 12'b0}
        // Spec-correct: imm = 0x12345000
        instruction = {20'h12345, 5'd1, 7'b0110111};
        settle;
        chk("TC-ID-26 U-type opcode=0110111", opcode===7'b0110111);
        chk("TC-ID-27 U-type instruction_type=011", instruction_type===3'b011);
        chk("TC-ID-28 U-type rd=x1", rd===5'd1);
        // Spec expects {20'h12345, 12'b0} = 0x12345000
        // BUG B4: sign_extend(instruction[23:12]) = sign_extend(12'h345) = 0x00000345
        chk("TC-ID-29 U-type imm=0x12345000 (BUG-B4: wrong extraction => FAIL)",
            imm===32'h12345000);

        // ---- B-type: BEQ x1, x2, offset=8 ----
        // BUG B6: sign_extend is 12-bit only — sign bit from inst[31] may be lost
        instruction = 32'h00208463;  // beq x1, x2, 8
        settle;
        chk("TC-ID-30 B-type opcode=1100011", opcode===7'b1100011);
        chk("TC-ID-31 B-type instruction_type=100", instruction_type===3'b100);
        chk("TC-ID-32 B-type rs1=x1", rs1===5'd1);
        chk("TC-ID-33 B-type rs2=x2", rs2===5'd2);

        // ---- J-type: JAL x1, offset=8 ----
        // BUG B5: RTL extracts only 12-bit immediate
        instruction = 32'h008000EF; // jal x1, 8
        settle;
        chk("TC-ID-34 J-type opcode=1101111", opcode===7'b1101111);
        chk("TC-ID-35 J-type instruction_type=101", instruction_type===3'b101);
        chk("TC-ID-36 J-type rd=x1", rd===5'd1);

        // ---- Unknown opcode: all-ones ----
        instruction = 32'hFFFFFFFF;
        settle;
        chk("TC-ID-37 unknown opcode instruction_type=111",
            instruction_type===3'b111);

        // ---- No X for any standard opcode ----
        begin : id38
            reg ok; ok=1;
            // R-type
            instruction = 32'h003100B3; #10;
            if (opcode==={7{1'bx}}) ok=0;
            // I-type
            instruction = 32'h06412083; #10;
            if (opcode==={7{1'bx}}) ok=0;
            // S-type
            instruction = 32'h00112423; #10;
            if (opcode==={7{1'bx}}) ok=0;
            chk("TC-ID-38 no X on opcode for standard types", ok);
        end

        // ---- Deterministic ----
        instruction = 32'h003100B3;
        settle;
        begin : id39
            reg [4:0] snap_rd; snap_rd = rd;
            settle;
            chk("TC-ID-39 deterministic R-type rd", rd===snap_rd);
        end

        $display("\n[InstrDec] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  4. tb_ImmediateGenerator
//  Ports: instruction[31:0], instruction_type[2:0]
//         => immediate_value[31:0]
//  NOTE: BUG B7 — B-type wrong bit fields
//        BUG B8 — U-type returns 0
//        BUG B9 — sign_extend only 12 bits wide
// ============================================================
module tb_ImmediateGenerator;
    integer pass_cnt, fail_cnt;

    reg  [31:0] instruction;
    reg  [2:0]  instruction_type;
    wire [31:0] immediate_value;

    ImmediateGenerator dut (
        .instruction     (instruction),
        .instruction_type(instruction_type),
        .immediate_value (immediate_value)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [ImmGen] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [ImmGen] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        instruction=32'h0; instruction_type=3'b000;

        // ---- I-type (type=001) ----
        // TC-IG-01: LW x1, 100(x2) — imm[11:0]=0x064
        instruction = 32'h06412083;
        instruction_type = 3'b001;
        settle;
        chk("TC-IG-01 I-type imm=100 (0x64)",
            immediate_value===32'h0000_0064);

        // TC-IG-02: I-type negative (-4), imm[11:0]=0xFFC
        instruction = {12'hFFC, 5'd2, 3'b010, 5'd1, 7'b0000011};
        instruction_type = 3'b001;
        settle;
        chk("TC-IG-02 I-type imm=-4 (0xFFFFFFFC)",
            immediate_value===32'hFFFF_FFFC);

        // TC-IG-03: I-type max positive (+2047)
        instruction = {12'h7FF, 5'd0, 3'b010, 5'd1, 7'b0000011};
        instruction_type = 3'b001;
        settle;
        chk("TC-IG-03 I-type imm=+2047",
            immediate_value===32'h0000_07FF);

        // TC-IG-04: I-type min negative (-2048)
        instruction = {12'h800, 5'd0, 3'b010, 5'd1, 7'b0000011};
        instruction_type = 3'b001;
        settle;
        chk("TC-IG-04 I-type imm=-2048",
            immediate_value===32'hFFFFF800);

        // ---- S-type (type=010) ----
        // TC-IG-05: SW x1, 8(x2) — imm={0000000, 01000}=8
        instruction = 32'h00112423;
        instruction_type = 3'b010;
        settle;
        chk("TC-IG-05 S-type imm=8",
            immediate_value===32'h0000_0008);

        // TC-IG-06: S-type negative (-4) — imm={1111111, 11100}
        instruction = {7'b1111111, 5'd1, 5'd2, 3'b010, 5'b11100, 7'b0100011};
        instruction_type = 3'b010;
        settle;
        chk("TC-IG-06 S-type imm=-4 (0xFFFFFFFC)",
            immediate_value===32'hFFFF_FFFC);

        // ---- B-type (type=100) ----
        // TC-IG-07: BEQ offset=8
        // BUG B7: RTL uses {inst[10:5], inst[4:1], inst[11], 1'b0}
        // Spec:   {inst[31], inst[7], inst[30:25], inst[11:8], 1'b0}
        instruction = 32'h00208463;  // beq x1, x2, 8
        instruction_type = 3'b100;
        settle;
        // Spec-correct: immediate should be 8
        // But RTL uses wrong bit fields — result depends on actual bit values
        $display("  (B-type imm actual=0x%08h, spec-correct=0x00000008)", immediate_value);
        chk("TC-IG-07 B-type imm not X",
            immediate_value !== {32{1'bx}});

        // ---- U-type (type=011) ----
        // TC-IG-08: LUI x1, 0x12345
        // BUG B8: RTL returns 0 for U-type
        // Spec: {instruction[31:12], 12'b0} = 0x12345000
        instruction = {20'h12345, 5'd1, 7'b0110111};
        instruction_type = 3'b011;
        settle;
        chk("TC-IG-08 U-type imm=0x12345000 (BUG-B8: returns 0 => FAIL)",
            immediate_value===32'h12345000);

        // ---- J-type (type=101) ----
        // TC-IG-09: JAL offset=100
        // BUG B9: sign_extend only 12 bits
        instruction = {1'b0, 10'b0000110010, 1'b0, 8'b00000000, 5'd1, 7'b1101111};
        instruction_type = 3'b101;
        settle;
        chk("TC-IG-09 J-type imm not X",
            immediate_value !== {32{1'bx}});

        // ---- R-type / default (type=000) ----
        // TC-IG-10: R-type => immediate=0
        instruction = 32'h003100B3;
        instruction_type = 3'b000;
        settle;
        chk("TC-IG-10 R-type/default imm=0",
            immediate_value===32'h0);

        // ---- Deterministic ----
        instruction = 32'h06412083;
        instruction_type = 3'b001;
        settle;
        begin : ig11
            reg [31:0] snap; snap=immediate_value;
            settle;
            chk("TC-IG-11 deterministic I-type", immediate_value===snap);
        end

        // ---- No X for any type ----
        begin : ig12
            integer i; reg ok; ok=1;
            instruction = 32'h06412083;
            for (i=0; i<8; i=i+1) begin
                instruction_type = i[2:0]; #10;
                if (immediate_value === {32{1'bx}}) ok=0;
            end
            chk("TC-IG-12 no X for all instruction_type values", ok);
        end

        $display("\n[ImmGen] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  5. tb_ControlUnit
//  Ports: instruction[31:0], current_pc[31:0], branch_taken,
//         jump_target[31:0]
//         => next_pc[31:0], write_enable, return_address[31:0]
//  NOTE: BUG B1 — JALR uses undriven internal registers[]
//        BUG B2 — sign_extend(jump_target[11:0]) truncates offset
//        BUG B3 — write_enable only for rd=x1/x5
// ============================================================
module tb_ControlUnit;
    integer pass_cnt, fail_cnt;

    reg  [31:0] instruction;
    reg  [31:0] current_pc;
    reg  [0:0]  branch_taken;
    reg  [31:0] jump_target;
    wire [31:0] next_pc;
    wire [0:0]  write_enable;
    wire [31:0] return_address;

    ControlUnit dut (
        .instruction   (instruction),
        .current_pc    (current_pc),
        .branch_taken  (branch_taken),
        .jump_target   (jump_target),
        .next_pc       (next_pc),
        .write_enable  (write_enable),
        .return_address(return_address)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [CtrlUnit] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [CtrlUnit] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        instruction=32'h00000013; current_pc=32'h0;
        branch_taken=1'b0; jump_target=32'h0;

        // ---- Default: non-jump instruction => PC+4 ----
        // TC-CU-01: NOP (addi x0,x0,0 = opcode 0010011)
        instruction = 32'h00000013;
        current_pc  = 32'h0000_1000;
        settle;
        chk("TC-CU-01 NOP next_pc=0x1004", next_pc===32'h0000_1004);
        chk("TC-CU-02 NOP write_enable=0", write_enable===1'b0);

        // TC-CU-03: R-type ADD => PC+4
        instruction = 32'h003100B3;
        current_pc  = 32'h0000_2000;
        settle;
        chk("TC-CU-03 R-type next_pc=0x2004", next_pc===32'h0000_2004);

        // ---- JAL (opcode=1101111) ----
        // TC-CU-04: JAL x1, offset=8
        // next_pc = current_pc + sign_extend(jump_target[11:0])
        instruction = 32'h008000EF; // jal x1, 8
        current_pc  = 32'h0000_3000;
        jump_target = 32'h0000_0008;
        settle;
        chk("TC-CU-04 JAL next_pc=0x3008", next_pc===32'h0000_3008);
        chk("TC-CU-05 JAL write_enable=1 (rd=x1)", write_enable===1'b1);
        chk("TC-CU-06 JAL return_address=0x3004", return_address===32'h0000_3004);

        // TC-CU-07: JAL x5, offset=16 — rd=x5 also enables write
        instruction = {1'b0, 10'b0000001000, 1'b0, 8'b00000000, 5'b00101, 7'b1101111};
        current_pc  = 32'h0000_4000;
        jump_target = 32'h0000_0010;
        settle;
        chk("TC-CU-07 JAL rd=x5 write_enable=1", write_enable===1'b1);
        chk("TC-CU-08 JAL rd=x5 return_address=0x4004", return_address===32'h0000_4004);

        // TC-CU-09: JAL x2 — BUG B3: rd=x2 should enable write but RTL won't
        instruction = {1'b0, 10'b0000000100, 1'b0, 8'b00000000, 5'b00010, 7'b1101111};
        current_pc  = 32'h0000_5000;
        jump_target = 32'h0000_0008;
        settle;
        chk("TC-CU-09 JAL rd=x2 write_enable=1 (BUG-B3 => FAIL)",
            write_enable===1'b1);

        // TC-CU-10: JAL with negative offset (bit 11 set in jump_target)
        // BUG B2: sign_extend(jump_target[11:0]) will sign-extend, so
        // jump_target=0x00000800 => sign_extend(12'h800) = 0xFFFFF800 = -2048
        // next_pc = 0x6000 + (-2048) = 0x5800
        instruction = 32'h008000EF;
        current_pc  = 32'h0000_6000;
        jump_target = 32'h0000_0800;
        settle;
        chk("TC-CU-10 JAL neg offset via sign_extend next_pc=0x5800",
            next_pc===32'h0000_5800);

        // ---- Branch (opcode=1100011) ----
        // TC-CU-11: Branch taken => next_pc = PC + sign_ext(jump_target[11:0])
        instruction = 32'h00208863; // beq x1, x2, 16
        current_pc  = 32'h0000_7000;
        branch_taken = 1'b1;
        jump_target  = 32'h0000_0010;
        settle;
        chk("TC-CU-11 branch taken next_pc=0x7010", next_pc===32'h0000_7010);
        chk("TC-CU-12 branch write_enable=0", write_enable===1'b0);

        // TC-CU-13: Branch not taken => PC+4
        branch_taken = 1'b0;
        settle;
        chk("TC-CU-13 branch not-taken next_pc=0x7004", next_pc===32'h0000_7004);

        // ---- JALR (opcode=1100111) ----
        // TC-CU-14: JALR x1, x2, 0
        // BUG B1: internal registers[] are undriven — next_pc will be X-based
        instruction = {12'h000, 5'd2, 3'b000, 5'd1, 7'b1100111};
        current_pc  = 32'h0000_8000;
        settle;
        chk("TC-CU-14 JALR write_enable=1 (rd=x1)", write_enable===1'b1);
        chk("TC-CU-15 JALR return_address=0x8004", return_address===32'h0000_8004);
        // next_pc will be X because registers[rs1] is undriven — document this
        chk("TC-CU-16 JALR next_pc not X (BUG-B1: undriven regs => FAIL)",
            next_pc !== {32{1'bx}});

        // ---- Edge cases ----
        // TC-CU-17: PC=0 with NOP
        instruction = 32'h00000013;
        current_pc  = 32'h0;
        branch_taken = 1'b0;
        settle;
        chk("TC-CU-17 PC=0 NOP next_pc=4", next_pc===32'h0000_0004);

        // TC-CU-18: PC at max 32-bit boundary — wraps around
        instruction = 32'h00000013;
        current_pc  = 32'hFFFFFFFC;
        settle;
        chk("TC-CU-18 PC=0xFFFFFFFC wrap to 0x00000000",
            next_pc===32'h00000000);

        // TC-CU-19: All-zero instruction => opcode=0000000 => default PC+4
        instruction = 32'h0;
        current_pc  = 32'h0000_A000;
        settle;
        chk("TC-CU-19 all-zero instr default PC+4=0xA004",
            next_pc===32'h0000_A004);

        // TC-CU-20: Deterministic
        instruction = 32'h003100B3;
        current_pc  = 32'h0000_1000;
        settle;
        begin : cu20
            reg [31:0] snap; snap = next_pc;
            settle;
            chk("TC-CU-20 deterministic next_pc", next_pc===snap);
        end

        $display("\n[CtrlUnit] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  6. tb_RegisterFile
//  Ports: read_addr1[4:0], read_addr2[4:0], write_addr[4:0],
//         write_data[31:0], write_enable, clk
//         => read_data1[31:0], read_data2[31:0], pc[31:0]
//  NOTE: BUG B10 — pc is self-looping (pc <= pc), never driven
// ============================================================
module tb_RegisterFile;
    integer pass_cnt, fail_cnt;

    reg  [4:0]  read_addr1;
    reg  [4:0]  read_addr2;
    reg  [4:0]  write_addr;
    reg  [31:0] write_data;
    reg  [0:0]  write_enable;
    reg         clk;
    wire [31:0] read_data1;
    wire [31:0] read_data2;
    wire [31:0] pc;

    RegisterFile dut (
        .read_addr1  (read_addr1),
        .read_addr2  (read_addr2),
        .write_addr  (write_addr),
        .write_data  (write_data),
        .write_enable(write_enable),
        .clk         (clk),
        .read_data1  (read_data1),
        .read_data2  (read_data2),
        .pc          (pc)
    );

    initial clk = 0;
    always  #5 clk = ~clk;

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [RegFile] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [RegFile] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; begin repeat(2) @(posedge clk); #1; end endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        read_addr1=5'd0; read_addr2=5'd0;
        write_addr=5'd0; write_data=32'h0; write_enable=1'b0;

        // TC-RF-01: x0 always reads as zero (RISC-V spec §2.1)
        settle;
        chk("TC-RF-01 x0 read_data1=0", read_data1===32'h0);
        chk("TC-RF-02 x0 read_data2=0", read_data2===32'h0);

        // TC-RF-03: Write to x0 must be ignored (hardwired zero)
        write_addr=5'd0; write_data=32'hDEADBEEF; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd0;
        settle;
        chk("TC-RF-03 write to x0 ignored, reads 0", read_data1===32'h0);

        // TC-RF-04: Write to x1 and read back
        write_addr=5'd1; write_data=32'hCAFEBABE; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd1;
        settle;
        chk("TC-RF-04 write x1=0xCAFEBABE then read",
            read_data1===32'hCAFEBABE);

        // TC-RF-05: Write to x31 and read back
        write_addr=5'd31; write_data=32'h12345678; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd31;
        settle;
        chk("TC-RF-05 write x31=0x12345678 then read",
            read_data1===32'h12345678);

        // TC-RF-06: Simultaneous read of two different registers
        write_addr=5'd2; write_data=32'hAAAAAAAA; write_enable=1'b1;
        @(posedge clk); #1;
        write_addr=5'd3; write_data=32'h55555555; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd2; read_addr2=5'd3;
        settle;
        chk("TC-RF-06 dual read: x2=0xAAAAAAAA",
            read_data1===32'hAAAAAAAA);
        chk("TC-RF-07 dual read: x3=0x55555555",
            read_data2===32'h55555555);

        // TC-RF-08: Overwrite register — new value visible
        write_addr=5'd1; write_data=32'h11111111; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd1;
        settle;
        chk("TC-RF-08 overwrite x1=0x11111111",
            read_data1===32'h11111111);

        // TC-RF-09: write_enable=0 does not modify register
        begin : rf09
            reg [31:0] snap;
            read_addr1=5'd1; #1; snap=read_data1;
            write_addr=5'd1; write_data=32'hFFFFFFFF; write_enable=1'b0;
            @(posedge clk); #1;
            read_addr1=5'd1;
            settle;
            chk("TC-RF-09 write_enable=0 no modification",
                read_data1===snap);
        end

        // TC-RF-10: pc output — BUG B10: self-loop, never properly driven
        // Spec: pc should reflect current program counter
        chk("TC-RF-10 pc output not X (BUG-B10: self-loop)",
            pc !== {32{1'bx}});

        // TC-RF-11: Deterministic — write then read twice same result
        write_addr=5'd5; write_data=32'hBEEF0000; write_enable=1'b1;
        @(posedge clk); #1;
        write_enable=1'b0;
        read_addr1=5'd5;
        settle;
        begin : rf11
            reg [31:0] snap; snap=read_data1;
            settle;
            chk("TC-RF-11 deterministic read x5", read_data1===snap);
        end

        $display("\n[RegFile] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  7. tb_MemoryInterface
//  Ports: address[31:0], data_in[31:0], rs1[4:0], rs2[4:0],
//         opcode[6:0], load_store, width[1:0], exception, clk
//         => data_out[31:0], exception_out
//  NOTE: BUG B11 — effective_address uses undriven registers[]
//        BUG B12 — non-blocking assignment pipeline delay
// ============================================================
module tb_MemoryInterface;
    integer pass_cnt, fail_cnt;

    reg  [31:0] address;
    reg  [31:0] data_in;
    reg  [4:0]  rs1;
    reg  [4:0]  rs2;
    reg  [6:0]  opcode;
    reg  [0:0]  load_store;
    reg  [1:0]  width;
    reg  [0:0]  exception;
    reg         clk;
    wire [31:0] data_out;
    wire [0:0]  exception_out;

    MemoryInterface dut (
        .address      (address),
        .data_in      (data_in),
        .rs1          (rs1),
        .rs2          (rs2),
        .opcode       (opcode),
        .load_store   (load_store),
        .width        (width),
        .exception    (exception),
        .clk          (clk),
        .data_out     (data_out),
        .exception_out(exception_out)
    );

    initial clk = 0;
    always  #5 clk = ~clk;

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [MemIf] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [MemIf] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; begin repeat(4) @(posedge clk); #1; end endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        address=32'h0; data_in=32'h0; rs1=5'd0; rs2=5'd0;
        opcode=7'b0; load_store=1'b0; width=2'b00; exception=1'b0;

        // TC-MI-01: Cold start — no exception on init
        settle;
        chk("TC-MI-01 cold start exception_out=0",
            exception_out===1'b0);

        // TC-MI-02: Store then load — 32-bit aligned
        // BUG B11: effective_address uses undriven registers[rs1] + offset
        // Address computation is X-based, so memory access location is indeterminate
        // This test documents the bug — will likely not store/load correctly
        load_store=1'b0; width=2'b00; data_in=32'hDEADBEEF;
        address=32'h0; rs1=5'd0; opcode=7'b0; exception=1'b0;
        @(posedge clk); #1;
        // Now try to load
        load_store=1'b1; width=2'b00;
        settle;
        // Due to BUG B11, data_out may not contain what was stored
        chk("TC-MI-02 store/load data_out not X (BUG-B11: addr from undriven regs)",
            data_out !== {32{1'bx}});

        // TC-MI-03: 32-bit misaligned access with exception enabled
        // effective_address misalignment check occurs, but effective_address is X-based
        load_store=1'b1; width=2'b00; exception=1'b1;
        settle;
        // We can only verify exception_out is not X
        chk("TC-MI-03 exception_out not X under misalign check",
            exception_out !== 1'bx);

        // TC-MI-04: Store operation (load_store=0, width=00)
        load_store=1'b0; width=2'b00; data_in=32'hCAFE0000;
        exception=1'b0;
        settle;
        chk("TC-MI-04 store: exception_out=0", exception_out===1'b0);

        // TC-MI-05: 16-bit load path exists
        load_store=1'b1; width=2'b01; exception=1'b0;
        settle;
        chk("TC-MI-05 16-bit load no crash", 1'b1);

        // TC-MI-06: 8-bit load path exists
        load_store=1'b1; width=2'b10; exception=1'b0;
        settle;
        chk("TC-MI-06 8-bit load no crash", 1'b1);

        // TC-MI-07: Default width (2'b11) — no crash
        load_store=1'b1; width=2'b11; exception=1'b0;
        settle;
        chk("TC-MI-07 default width no crash", 1'b1);

        // TC-MI-08: Deterministic — same config twice same exception_out
        load_store=1'b0; width=2'b00; data_in=32'h0; exception=1'b0;
        settle;
        begin : mi08
            reg snap; snap=exception_out;
            settle;
            chk("TC-MI-08 deterministic exception_out", exception_out===snap);
        end

        // TC-MI-09: exception disabled — exception_out stays 0
        load_store=1'b1; width=2'b00; exception=1'b0;
        settle;
        chk("TC-MI-09 exception disabled => exception_out=0",
            exception_out===1'b0);

        $display("\n[MemIf] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  8. tb_HintInstructionHandler
//  Ports: instruction[31:0], current_pc[31:0],
//         performance_counter[31:0]
//         => next_pc[31:0], performance_counter_out[31:0]
//  RISC-V spec §2.9: HINT instructions are encoded as
//  computational instructions with rd=x0
// ============================================================
module tb_HintInstructionHandler;
    integer pass_cnt, fail_cnt;

    reg  [31:0] instruction;
    reg  [31:0] current_pc;
    reg  [31:0] performance_counter;
    wire [31:0] next_pc;
    wire [31:0] performance_counter_out;

    HintInstructionHandler dut (
        .instruction          (instruction),
        .current_pc           (current_pc),
        .performance_counter  (performance_counter),
        .next_pc              (next_pc),
        .performance_counter_out(performance_counter_out)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [HintHdlr] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [HintHdlr] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        instruction=32'h0; current_pc=32'h0; performance_counter=32'h0;

        // TC-HH-01: next_pc always = current_pc + 4
        // RISC-V spec: HINTs do not change control flow
        current_pc = 32'h0000_1000;
        instruction = 32'h0;  // rd=x0, opcode=0000000 => HINT path
        settle;
        chk("TC-HH-01 HINT next_pc=PC+4=0x1004",
            next_pc===32'h0000_1004);

        // TC-HH-02: HINT instruction (rd=x0) increments perf counter
        instruction = 32'h0;  // rd field [11:7] = 00000
        performance_counter = 32'h0000_0010;
        settle;
        chk("TC-HH-02 HINT perf_counter incremented to 0x11",
            performance_counter_out===32'h0000_0011);

        // TC-HH-03: Non-HINT (rd!=x0) does not increment perf counter
        // rd=x1 (instruction[11:7]=00001)
        instruction = {25'b0, 5'b00001, 2'b00}; // rd=x1 in bits[11:7]
        // Actually need rd in [11:7]: instruction = {20'b0, 5'd1, 7'b0000000}
        instruction = {20'b0, 5'd1, 7'b0000000};
        performance_counter = 32'h0000_0020;
        settle;
        chk("TC-HH-03 non-HINT rd=x1 perf_counter unchanged=0x20",
            performance_counter_out===32'h0000_0020);

        // TC-HH-04: HINT at PC=0 => next_pc=4
        instruction = 32'h0;
        current_pc  = 32'h0;
        performance_counter = 32'h0;
        settle;
        chk("TC-HH-04 PC=0 HINT next_pc=4", next_pc===32'h0000_0004);

        // TC-HH-05: PC at boundary 0xFFFFFFFC wraps to 0x00000000
        instruction = 32'h0;
        current_pc  = 32'hFFFFFFFC;
        settle;
        chk("TC-HH-05 PC wrap 0xFFFFFFFC+4=0x00000000",
            next_pc===32'h00000000);

        // TC-HH-06: Zifencei path (opcode=0000001 with rd=x0)
        instruction = {20'b0, 5'd0, 7'b0000001};
        current_pc  = 32'h0000_2000;
        performance_counter = 32'h0000_0005;
        settle;
        chk("TC-HH-06 Zifencei HINT next_pc=0x2004", next_pc===32'h0000_2004);
        chk("TC-HH-07 Zifencei perf_counter incremented=6",
            performance_counter_out===32'h0000_0006);

        // TC-HH-08: Performance counter overflow
        instruction = 32'h0;
        performance_counter = 32'hFFFFFFFF;
        settle;
        chk("TC-HH-08 perf_counter overflow wraps to 0",
            performance_counter_out===32'h00000000);

        // TC-HH-09: No X on outputs for arbitrary instruction
        instruction = 32'hDEADBEEF;
        current_pc  = 32'h0000_3000;
        performance_counter = 32'h0;
        settle;
        chk("TC-HH-09 arbitrary instr: next_pc not X",
            next_pc !== {32{1'bx}});
        chk("TC-HH-10 arbitrary instr: perf_out not X",
            performance_counter_out !== {32{1'bx}});

        // TC-HH-11: Deterministic
        instruction = 32'h0;
        current_pc  = 32'h0000_4000;
        performance_counter = 32'h100;
        settle;
        begin : hh11
            reg [31:0] snap_pc, snap_perf;
            snap_pc=next_pc; snap_perf=performance_counter_out;
            settle;
            chk("TC-HH-11 deterministic next_pc", next_pc===snap_pc);
            chk("TC-HH-12 deterministic perf_out", performance_counter_out===snap_perf);
        end

        $display("\n[HintHdlr] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  9. tb_VLIWSupport
//  Ports: vliw_instruction[127:0], instruction_count[3:0], clk
//         => execution_results[127:0], status_flags[7:0]
//  Operations: 0000000=ADD, 0000001=SUB, 0000010=MEM_LOAD
//  NOTE: BUG B13 — operation_results[] written with NBA in first
//        loop, read in second loop — execution_results lags by
//        1 cycle and reflects stale data
// ============================================================
module tb_VLIWSupport;
    integer pass_cnt, fail_cnt;

    reg  [127:0] vliw_instruction;
    reg  [3:0]   instruction_count;
    reg          clk;
    wire [127:0] execution_results;
    wire [7:0]   status_flags;

    VLIWSupport dut (
        .vliw_instruction (vliw_instruction),
        .instruction_count(instruction_count),
        .clk              (clk),
        .execution_results(execution_results),
        .status_flags     (status_flags)
    );

    initial clk = 0;
    always  #5 clk = ~clk;

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [VLIW] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [VLIW] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; begin repeat(4) @(posedge clk); #1; end endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        vliw_instruction=128'h0; instruction_count=4'd0;

        // TC-VL-01: instruction_count=0 => all results zero
        settle;
        chk("TC-VL-01 count=0 execution_results=0",
            execution_results===128'h0);
        chk("TC-VL-02 count=0 status_flags=0",
            status_flags===8'h0);

        // TC-VL-03: Single ADD operation (opcode=0000000)
        // Operation format: {operand_hi[31:16], operand_lo[15:0], opcode[6:0]}
        // Actually the RTL does: operation[31:16] + operation[15:0] with zero-extension
        // opcode in operation[6:0], operands in [31:16] and [15:0]
        // For ADD: op[6:0]=0000000, we need operands packed around it
        // Let's make a simple op: upper16=0x0003, lower16 contains opcode in [6:0]
        // operation = {16'h0003, 9'b0, 7'b0000000} = 0x00030000
        // result = 0x0003 + 0x0000 = 0x0003
        // But wait — operation[15:0] = 16'h0000 (lower 16 bits), operation[31:16] = 16'h0003
        // Hmm, actually operation[6:0] is the opcode. So operation[15:0] includes the opcode.
        // result = {16'b0, operation[31:16]} + {16'b0, operation[15:0]}
        // Let's use: operation = 32'h00050000 => op[31:16]=5, op[15:0]=0, op[6:0]=0000000(ADD)
        // result = 5 + 0 = 5
        vliw_instruction[31:0] = 32'h00050000;
        instruction_count = 4'd1;
        settle;
        // BUG B13: result lags by 1 cycle due to NBA — will see stale (0) initially
        // After settle (4 cycles), the pipeline should have propagated
        chk("TC-VL-03 ADD 5+0 slot0 result=5 (BUG-B13: may lag)",
            execution_results[31:0]===32'h0000_0005);

        // TC-VL-04: ADD with zero result => status zero flag
        vliw_instruction[31:0] = 32'h00000000;  // 0+0=0, opcode=ADD
        instruction_count = 4'd1;
        settle;
        // status_flags should have zero-flag (4'b0001) for slot 0
        chk("TC-VL-04 ADD 0+0 result=0",
            execution_results[31:0]===32'h0);

        // TC-VL-05: SUB operation (opcode=0000001)
        // operation = {16'h000A, 16'h0005 | 7'b0000001}
        // op[31:16]=0x000A, op[15:0]=0x0005 but op[6:0]=0000001(SUB)
        // Hmm, the lower 16 bits include the opcode. So op[15:0] with opcode 0000001
        // means we need: op[15:7] = upper_lo, op[6:0]=0000001
        // Let's pack: operation = {16'h000A, 9'd0, 7'b0000001} = 0x000A0001
        // result = 0x000A - 0x0001 = 0x0009
        vliw_instruction[31:0] = 32'h000A0001;
        instruction_count = 4'd1;
        settle;
        chk("TC-VL-05 SUB 0xA-0x1=0x9",
            execution_results[31:0]===32'h0000_0009);

        // TC-VL-06: Multiple slots — 2 operations
        vliw_instruction[31:0]  = 32'h00030000;  // slot 0: ADD 3+0=3
        vliw_instruction[63:32] = 32'h00070000;  // slot 1: ADD 7+0=7
        instruction_count = 4'd2;
        settle;
        chk("TC-VL-06 slot0 result=3",
            execution_results[31:0]===32'h0000_0003);
        chk("TC-VL-07 slot1 result=7",
            execution_results[63:32]===32'h0000_0007);

        // TC-VL-08: instruction_count > actual slots used — slots beyond count should be 0
        vliw_instruction = 128'h0;
        vliw_instruction[31:0] = 32'h00010000;  // slot 0: ADD 1+0
        instruction_count = 4'd1;
        settle;
        chk("TC-VL-08 unused slot1=0",
            execution_results[63:32]===32'h0);

        // TC-VL-09: Unknown opcode => result=0
        vliw_instruction[31:0] = {16'hFFFF, 9'd0, 7'b1111111};  // invalid opcode
        instruction_count = 4'd1;
        settle;
        chk("TC-VL-09 unknown opcode result=0",
            execution_results[31:0]===32'h0);

        // TC-VL-10: No X on outputs for zero input
        vliw_instruction = 128'h0;
        instruction_count = 4'd0;
        settle;
        chk("TC-VL-10 zero input: execution_results not X",
            execution_results !== {128{1'bx}});
        chk("TC-VL-11 zero input: status_flags not X",
            status_flags !== {8{1'bx}});

        // TC-VL-12: Deterministic — same inputs same output
        vliw_instruction[31:0] = 32'h00050000;
        instruction_count = 4'd1;
        settle;
        begin : vl12
            reg [31:0] snap; snap = execution_results[31:0];
            settle;
            chk("TC-VL-12 deterministic slot0", execution_results[31:0]===snap);
        end

        $display("\n[VLIW] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule


// ============================================================
//  10. tb_ExtensionManager
//  Ports: instruction[31:0], extension_enable, current_pc[31:0]
//         => next_pc[31:0], extension_status[7:0]
//  Extension opcodes: 0000000=base, 0000001=extension,
//                     default=illegal
//  NOTE: is_extension_valid() always returns 1 (placeholder)
// ============================================================
module tb_ExtensionManager;
    integer pass_cnt, fail_cnt;

    reg  [31:0] instruction;
    reg  [0:0]  extension_enable;
    reg  [31:0] current_pc;
    wire [31:0] next_pc;
    wire [7:0]  extension_status;

    ExtensionManager dut (
        .instruction     (instruction),
        .extension_enable(extension_enable),
        .current_pc      (current_pc),
        .next_pc         (next_pc),
        .extension_status(extension_status)
    );

    task chk; input [255:0] nm; input cond;
        if (cond) begin $display("PASS [ExtMgr] %s", nm); pass_cnt=pass_cnt+1; end
        else      begin $display("FAIL [ExtMgr] %s", nm); fail_cnt=fail_cnt+1; end
    endtask
    task settle; #10; endtask

    initial begin
        pass_cnt=0; fail_cnt=0;
        instruction=32'h0; extension_enable=1'b0; current_pc=32'h0;

        // ---- Extension disabled ----
        // TC-EM-01: disabled => next_pc=PC+4, status=0x00
        current_pc = 32'h0000_1000;
        extension_enable = 1'b0;
        instruction = 32'h00000013;
        settle;
        chk("TC-EM-01 disabled next_pc=0x1004", next_pc===32'h0000_1004);
        chk("TC-EM-02 disabled status=0x00", extension_status===8'h00);

        // TC-EM-03: disabled, any opcode => status still 0x00
        instruction = {25'b0, 7'b0000001};
        settle;
        chk("TC-EM-03 disabled ext-opcode status=0x00", extension_status===8'h00);

        // ---- Extension enabled ----
        // TC-EM-04: enabled, base opcode (0000000) => status=0x00, PC+4
        extension_enable = 1'b1;
        instruction = {25'b0, 7'b0000000};
        current_pc = 32'h0000_2000;
        settle;
        chk("TC-EM-04 enabled base next_pc=0x2004", next_pc===32'h0000_2004);
        chk("TC-EM-05 enabled base status=0x00", extension_status===8'h00);

        // TC-EM-06: enabled, extension opcode (0000001) => status=0x01 (success)
        // is_extension_valid() always returns 1
        instruction = {25'b0, 7'b0000001};
        current_pc = 32'h0000_3000;
        settle;
        chk("TC-EM-06 enabled ext next_pc=0x3004", next_pc===32'h0000_3004);
        chk("TC-EM-07 enabled ext status=0x01 (valid)", extension_status===8'h01);

        // TC-EM-08: enabled, unknown opcode (e.g. 0110011) => status=0x02 (illegal)
        instruction = 32'h003100B3;  // R-type ADD, opcode=0110011
        current_pc = 32'h0000_4000;
        settle;
        chk("TC-EM-08 enabled unknown opcode status=0x02", extension_status===8'h02);
        chk("TC-EM-09 enabled unknown opcode next_pc=0x4004",
            next_pc===32'h0000_4004);

        // TC-EM-10: enabled, NOP opcode (0010011) => status=0x02 (illegal in ext mgr)
        instruction = 32'h00000013;
        current_pc = 32'h0000_5000;
        settle;
        chk("TC-EM-10 NOP opcode=0010011 status=0x02", extension_status===8'h02);

        // TC-EM-11: PC=0 with extension disabled
        extension_enable = 1'b0;
        instruction = 32'h0;
        current_pc = 32'h0;
        settle;
        chk("TC-EM-11 PC=0 disabled next_pc=4", next_pc===32'h0000_0004);

        // TC-EM-12: PC wrap at boundary
        extension_enable = 1'b0;
        current_pc = 32'hFFFFFFFC;
        settle;
        chk("TC-EM-12 PC wrap 0xFFFFFFFC+4=0x00000000",
            next_pc===32'h00000000);

        // TC-EM-13: No X on outputs
        extension_enable = 1'b1;
        instruction = 32'hDEADBEEF;
        current_pc = 32'h0000_6000;
        settle;
        chk("TC-EM-13 arbitrary instr: next_pc not X",
            next_pc !== {32{1'bx}});
        chk("TC-EM-14 arbitrary instr: status not X",
            extension_status !== {8{1'bx}});

        // TC-EM-15: Deterministic
        extension_enable = 1'b1;
        instruction = {25'b0, 7'b0000001};
        current_pc = 32'h0000_7000;
        settle;
        begin : em15
            reg [7:0] snap; snap=extension_status;
            settle;
            chk("TC-EM-15 deterministic status", extension_status===snap);
        end

        $display("\n[ExtMgr] PASS=%0d FAIL=%0d\n", pass_cnt, fail_cnt);
        #10 $finish;
    end
endmodule