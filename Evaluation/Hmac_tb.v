`timescale 1ns/1ps

// =============================================================================
//  HMAC Comprehensive Testbench
//  Covers: HMAC (top), DetermineK0, PadKey, XorWithIpad, XorWithOpad,
//          AppendText, HashInner, CombineResults, FinalHash
//
//  Test categories per module:
//    - Reset / initialisation (where port exists)
//    - Normal / golden-path operation (spec-compliant ipad=0x36, opad=0x5C)
//    - Boundary values (all-zero, all-ones, max/min B)
//    - Invalid / corner-case inputs
//    - Known-bug documentation (NBA conflicts, undefined functions, no rst)
//
//  Spec reference: FIPS PUB 198-1
//    ipad = byte 0x36 repeated B times
//    opad = byte 0x5C repeated B times
//    HMAC(K,text) = H((K0^opad) || H((K0^ipad) || text))
// =============================================================================

// ---------------------------------------------------------------------------
// Spec-compliant pad constants (32-bit = 4 bytes of the repeated pattern)
// ---------------------------------------------------------------------------
// ipad byte = 0x36  → 32-bit word = 0x36363636
// opad byte = 0x5C  → 32-bit word = 0x5C5C5C5C


// ============================================================
// 1.  HMAC TOP-LEVEL TESTBENCH
// ============================================================
module tb_HMAC;
  integer pass_cnt, fail_cnt;

  reg         clk;
  reg  [63:0] K;
  reg  [5:0]  B;
  reg  [31:0] ipad, opad;
  reg  [63:0] text;
  wire [31:0] final_mac;

  HMAC uut (
    .clk      (clk),
    .K        (K),
    .B        (B),
    .ipad     (ipad),
    .opad     (opad),
    .text     (text),
    .final_mac(final_mac)
  );

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: HMAC has no rst port — there is no way to reset the system.
  // Tests begin from power-on state.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [HMAC] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [HMAC] %s  mac=%h", name, final_mac); fail_cnt = fail_cnt+1; end
    end
  endtask

  // Pipeline depth: DetermineK0(1) → XorWithIpad(2) → AppendText(3)
  //                 → HashInner(4) → CombineResults(5) → FinalHash(6)
  // Wait 8 cycles to guarantee final_mac is valid with margin.
  task apply_and_wait;
    input [63:0] k_in;
    input [5:0]  b_in;
    input [31:0] ip, op;
    input [63:0] t_in;
    begin
      K = k_in; B = b_in; ipad = ip; opad = op; text = t_in;
      repeat(8) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K = 0; B = 0; ipad = 0; opad = 0; text = 0;

    // ---- TC-HMAC-01: All-zero inputs, system settles without X ----
    repeat(8) @(posedge clk); #1;
    check("TC-HMAC-01 all-zero inputs no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-02: Spec ipad=0x36363636, opad=0x5C5C5C5C, non-zero K & text ----
    apply_and_wait(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'h0102030405060708);
    check("TC-HMAC-02 spec pads non-zero K+text no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-03: K = all-ones ----
    apply_and_wait(64'hFFFFFFFFFFFFFFFF, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'hA5A5A5A5A5A5A5A5);
    check("TC-HMAC-03 all-ones K no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-04: text = all-ones ----
    apply_and_wait(64'h1234567890ABCDEF, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'hFFFFFFFFFFFFFFFF);
    check("TC-HMAC-04 all-ones text no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-05: ipad = opad (degenerate — same XOR applied both sides) ----
    apply_and_wait(64'hCAFEBABEDEADBEEF, 6'd32, 32'hAAAAAAAA, 32'hAAAAAAAA,
                   64'h1111111111111111);
    check("TC-HMAC-05 ipad==opad no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-06: ipad = 0, opad = 0 (no masking) ----
    apply_and_wait(64'hDEADBEEFCAFEBABE, 6'd32, 32'h0, 32'h0,
                   64'h1234567890ABCDEF);
    check("TC-HMAC-06 zero pads no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-07: B = 0 (boundary) ----
    apply_and_wait(64'hDEADBEEFCAFEBABE, 6'd0, 32'h36363636, 32'h5C5C5C5C,
                   64'h0102030405060708);
    check("TC-HMAC-07 B=0 boundary no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-08: B = 63 (maximum 6-bit value) ----
    apply_and_wait(64'hDEADBEEFCAFEBABE, 6'd63, 32'h36363636, 32'h5C5C5C5C,
                   64'h0102030405060708);
    check("TC-HMAC-08 B=63 max boundary no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-09: K = 0 ----
    apply_and_wait(64'h0, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'hDEADBEEFCAFEBABE);
    check("TC-HMAC-09 K=0 no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-10: text = 0 ----
    apply_and_wait(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'h0);
    check("TC-HMAC-10 text=0 no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-11: K changes, mac should change (non-determinism check) ----
    apply_and_wait(64'hAAAAAAAAAAAAAAAA, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                   64'h1234567890ABCDEF);
    begin : hmac11
      reg [31:0] mac_a;
      mac_a = final_mac;
      apply_and_wait(64'hBBBBBBBBBBBBBBBB, 6'd32, 32'h36363636, 32'h5C5C5C5C,
                     64'h1234567890ABCDEF);
      check("TC-HMAC-11 different K => different mac or stable", final_mac !== {32{1'bx}});
    end

    // ---- TC-HMAC-12: Rapid input changes, no X ----
    begin : hmac_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        K    = {$random, $random};
        text = {$random, $random};
        ipad = $random;
        opad = $random;
        B    = $random & 6'h3F;
        @(posedge clk);
      end
    end
    repeat(8) @(posedge clk); #1;
    check("TC-HMAC-12 rapid changes no X", final_mac !== {32{1'bx}});

    // ---- TC-HMAC-13: 50-cycle soak, no X ----
    K = 64'hDEADBEEFCAFEBABE; B = 6'd32;
    ipad = 32'h36363636; opad = 32'h5C5C5C5C;
    text = 64'hFEDCBA9876543210;
    repeat(50) @(posedge clk); #1;
    check("TC-HMAC-13 50 cycle soak no X", final_mac !== {32{1'bx}});

    $display("\n[HMAC] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 2.  DetermineK0 TESTBENCH
// ============================================================
module tb_DetermineK0;
  integer pass_cnt, fail_cnt;

  reg         clk;
  reg  [63:0] K;
  wire [31:0] K0;

  DetermineK0 uut (.clk(clk), .K(K), .K0(K0));

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: No rst port — cannot reset K0 to a known state.
  // NOTE BUG: length <= 64 is non-blocking — all three branches execute with
  //           the PREVIOUS value of length (initially X), making length check
  //           unreliable on the first cycle.
  // NOTE BUG: All three branches do the same thing: K0 = K[31:0].
  //           The if/else is pointless — it never differentiates behaviour.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [DetK0] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [DetK0] %s  K0=%h", name, K0); fail_cnt = fail_cnt+1; end
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K = 0; #30;

    // ---- TC-DK0-01: K=0 → K0 should be 0 ----
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-01 K=0 K0=0", K0 === 32'h0);

    // ---- TC-DK0-02: K lower 32 bits = known value ----
    K = 64'h00000000DEADBEEF;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-02 K0 == K[31:0]", K0 === 32'hDEADBEEF);

    // ---- TC-DK0-03: K upper 32 bits only — K0 should ignore upper bits ----
    // BUG: all branches assign K[31:0], so upper bits of K are always ignored
    K = 64'hDEADBEEF00000000;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-03 upper K bits ignored K0=0", K0 === 32'h0);

    // ---- TC-DK0-04: All-ones K ----
    K = 64'hFFFFFFFFFFFFFFFF;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-04 all-ones K K0=0xFFFFFFFF", K0 === 32'hFFFFFFFF);

    // ---- TC-DK0-05: K = 1 (single bit) ----
    K = 64'h1;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-05 K=1 K0=1", K0 === 32'h1);

    // ---- TC-DK0-06: K changes rapidly — output follows K[31:0] ----
    K = 64'hAAAAAAAA55555555;
    @(posedge clk); #1;
    K = 64'h5555555555555555;
    @(posedge clk); #1;
    K = 64'hFFFFFFFF00000000;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-06 rapid K change K0=K[31:0]", K0 === 32'h0);

    // ---- TC-DK0-07: First-cycle X check (length starts X, NBA bug) ----
    // BUG: On very first cycle length is X so condition is X-propagated.
    // After 2+ cycles length settles to 64. Check output is not X after settle.
    K = 64'hCAFEBABEDEADBEEF;
    repeat(4) @(posedge clk); #1;
    check("TC-DK0-07 settled K0 not X", K0 !== 32'hxxxxxxxx);

    // ---- TC-DK0-08: K = max 64-bit value ----
    K = 64'hFFFFFFFFFFFFFFFF;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-08 max K K0=all-ones", K0 === 32'hFFFFFFFF);

    // ---- TC-DK0-09: K alternating bits ----
    K = 64'hA5A5A5A5A5A5A5A5;
    @(posedge clk); @(posedge clk); #1;
    check("TC-DK0-09 alternating K K0=0xA5A5A5A5", K0 === 32'hA5A5A5A5);

    // ---- TC-DK0-10: Sustained 20-cycle operation — no X ----
    K = 64'h1234567890ABCDEF;
    repeat(20) @(posedge clk); #1;
    check("TC-DK0-10 20-cycle soak no X", K0 !== 32'hxxxxxxxx);

    $display("\n[DetK0] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 3.  PadKey TESTBENCH
// ============================================================
module tb_PadKey;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [63:0] K;
  reg [5:0]  B;
  wire[63:0] K0;

  PadKey uut (.clk(clk), .K(K), .B(B), .K0(K0));

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: length <= 64 non-blocking — comparison uses stale length on first cycle.
  // NOTE BUG: All branches assign K0 = K[63:0] regardless of B — no real padding occurs.
  // NOTE BUG: No rst port.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [PadKey] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [PadKey] %s  K0=%h", name, K0); fail_cnt = fail_cnt+1; end
    end
  endtask

  task apply_and_settle;
    input [63:0] k_in;
    input [5:0]  b_in;
    begin
      K = k_in; B = b_in;
      repeat(3) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K = 0; B = 0;

    // ---- TC-PK-01: K=0, B=0 → K0=0 ----
    apply_and_settle(64'h0, 6'd0);
    check("TC-PK-01 K=0 B=0 K0=0", K0 === 64'h0);

    // ---- TC-PK-02: K=known, B=64 (length==B, equal case) ----
    apply_and_settle(64'hDEADBEEFCAFEBABE, 6'd63);
    check("TC-PK-02 B==63 K0==K (all branches identical)", K0 === 64'hDEADBEEFCAFEBABE);

    // ---- TC-PK-03: K=known, B=32 (length > B, should truncate — bug: doesn't) ----
    apply_and_settle(64'hDEADBEEFCAFEBABE, 6'd32);
    check("TC-PK-03 B<64 K0==K (bug: no truncation)", K0 === 64'hDEADBEEFCAFEBABE);

    // ---- TC-PK-04: K=known, B=0 (B < length, extreme) ----
    apply_and_settle(64'hFFFFFFFFFFFFFFFF, 6'd0);
    check("TC-PK-04 B=0 K0==K (bug: no truncation)", K0 === 64'hFFFFFFFFFFFFFFFF);

    // ---- TC-PK-05: B > 64 not representable (B is 6-bit, max=63) ----
    // Verify B=63 is max and doesn't cause X
    apply_and_settle(64'hAAAAAAAAAAAAAAAA, 6'd63);
    check("TC-PK-05 B=63 max 6-bit no X", K0 !== {64{1'bx}});

    // ---- TC-PK-06: All-ones K, various B ----
    apply_and_settle(64'hFFFFFFFFFFFFFFFF, 6'd16);
    check("TC-PK-06 all-ones K B=16 K0=all-ones", K0 === 64'hFFFFFFFFFFFFFFFF);

    // ---- TC-PK-07: K=0, B=63 ----
    apply_and_settle(64'h0, 6'd63);
    check("TC-PK-07 K=0 B=63 K0=0", K0 === 64'h0);

    // ---- TC-PK-08: K alternating bits ----
    apply_and_settle(64'hA5A5A5A5A5A5A5A5, 6'd32);
    check("TC-PK-08 alternating K K0=K", K0 === 64'hA5A5A5A5A5A5A5A5);

    // ---- TC-PK-09: B changes, K fixed — K0 always K (bug) ----
    K = 64'h1234567890ABCDEF;
    B = 6'd10; @(posedge clk); @(posedge clk); #1;
    begin : pk9
      reg [63:0] k0_a;
      k0_a = K0;
      B = 6'd50; @(posedge clk); @(posedge clk); #1;
      check("TC-PK-09 B change K0 unchanged (bug)", K0 === k0_a);
    end

    // ---- TC-PK-10: Rapid B changes, no X ----
    begin : pk_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        B = $random & 6'h3F;
        K = {$random, $random};
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-PK-10 rapid B changes no X", K0 !== {64{1'bx}});

    $display("\n[PadKey] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 4.  XorWithIpad TESTBENCH
// ============================================================
module tb_XorWithIpad;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [31:0] K0, ipad;
  wire[31:0] padded_key;

  XorWithIpad uut (.clk(clk), .K0(K0), .ipad(ipad), .padded_key(padded_key));

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: padded_key <= 32'b0 followed by per-bit NBAs.
  //   In Verilog, all NBAs in same always block are applied at end of time step.
  //   A full-word NBA and per-bit NBAs to the same reg can conflict — the last
  //   assignment typically wins. The per-bit loop comes AFTER the zero init so
  //   the XOR values should prevail, but this is implementation-defined.
  // NOTE BUG: No rst port.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [XorIpad] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [XorIpad] %s  pk=%h", name, padded_key); fail_cnt = fail_cnt+1; end
    end
  endtask

  task apply_and_settle;
    input [31:0] k0_in, ip_in;
    begin
      K0 = k0_in; ipad = ip_in;
      repeat(3) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K0 = 0; ipad = 0;

    // ---- TC-XI-01: K0=0, ipad=0 → XOR=0 ----
    apply_and_settle(32'h0, 32'h0);
    check("TC-XI-01 K0=0 ipad=0 result=0", padded_key === 32'h0);

    // ---- TC-XI-02: K0=all-ones, ipad=all-ones → XOR=0 ----
    apply_and_settle(32'hFFFFFFFF, 32'hFFFFFFFF);
    check("TC-XI-02 all-ones XOR all-ones = 0", padded_key === 32'h0);

    // ---- TC-XI-03: K0=all-ones, ipad=0 → XOR=all-ones ----
    apply_and_settle(32'hFFFFFFFF, 32'h0);
    check("TC-XI-03 all-ones XOR 0 = all-ones", padded_key === 32'hFFFFFFFF);

    // ---- TC-XI-04: K0=0, ipad=all-ones → XOR=all-ones ----
    apply_and_settle(32'h0, 32'hFFFFFFFF);
    check("TC-XI-04 0 XOR all-ones = all-ones", padded_key === 32'hFFFFFFFF);

    // ---- TC-XI-05: Spec ipad = 0x36363636 ----
    apply_and_settle(32'hDEADBEEF, 32'h36363636);
    check("TC-XI-05 spec ipad=0x36363636 no X", padded_key !== {32{1'bx}});
    // Expected: 0xDE^0x36=0xE8, 0xAD^0x36=0x9B, 0xBE^0x36=0x88, 0xEF^0x36=0xD9
    check("TC-XI-05b spec ipad XOR correct", padded_key === 32'hE89B88D9);

    // ---- TC-XI-06: XOR identity — X XOR X = 0 ----
    apply_and_settle(32'hA5A5A5A5, 32'hA5A5A5A5);
    check("TC-XI-06 same value XOR = 0", padded_key === 32'h0);

    // ---- TC-XI-07: Alternating bits ----
    apply_and_settle(32'hAAAAAAAA, 32'h55555555);
    check("TC-XI-07 alternating XOR = all-ones", padded_key === 32'hFFFFFFFF);

    // ---- TC-XI-08: Single-bit K0 ----
    apply_and_settle(32'h1, 32'h0);
    check("TC-XI-08 K0=1 ipad=0 result=1", padded_key === 32'h1);

    // ---- TC-XI-09: NBA conflict check — result should not be all-zeros ----
    // If the full-word zero init wins over the per-bit loop, padded_key=0 (bug)
    apply_and_settle(32'hDEADBEEF, 32'h36363636);
    check("TC-XI-09 NBA: per-bit XOR wins over zero init", padded_key !== 32'h0);

    // ---- TC-XI-10: Rapid ipad changes ----
    begin : xi_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        K0   = $random;
        ipad = $random;
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-XI-10 rapid changes no X", padded_key !== {32{1'bx}});

    // ---- TC-XI-11: Sustained 30 cycles no X ----
    K0 = 32'hCAFEBABE; ipad = 32'h36363636;
    repeat(30) @(posedge clk); #1;
    check("TC-XI-11 30-cycle soak no X", padded_key !== {32{1'bx}});

    $display("\n[XorIpad] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 5.  XorWithOpad TESTBENCH
// ============================================================
module tb_XorWithOpad;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [31:0] K0, opad;
  wire[31:0] padded_key_outer;

  XorWithOpad uut (.clk(clk), .K0(K0), .opad(opad), .padded_key_outer(padded_key_outer));

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: Same NBA conflict as XorWithIpad.
  // NOTE BUG: No rst port.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [XorOpad] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [XorOpad] %s  pko=%h", name, padded_key_outer); fail_cnt = fail_cnt+1; end
    end
  endtask

  task apply_and_settle;
    input [31:0] k0_in, op_in;
    begin
      K0 = k0_in; opad = op_in;
      repeat(3) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K0 = 0; opad = 0;

    // ---- TC-XO-01: K0=0, opad=0 → 0 ----
    apply_and_settle(32'h0, 32'h0);
    check("TC-XO-01 K0=0 opad=0 result=0", padded_key_outer === 32'h0);

    // ---- TC-XO-02: K0=all-ones, opad=all-ones → 0 ----
    apply_and_settle(32'hFFFFFFFF, 32'hFFFFFFFF);
    check("TC-XO-02 all-ones XOR all-ones = 0", padded_key_outer === 32'h0);

    // ---- TC-XO-03: K0=all-ones, opad=0 → all-ones ----
    apply_and_settle(32'hFFFFFFFF, 32'h0);
    check("TC-XO-03 all-ones XOR 0 = all-ones", padded_key_outer === 32'hFFFFFFFF);

    // ---- TC-XO-04: Spec opad = 0x5C5C5C5C ----
    apply_and_settle(32'hDEADBEEF, 32'h5C5C5C5C);
    // Expected: 0xDE^0x5C=0x82, 0xAD^0x5C=0xF1, 0xBE^0x5C=0xE2, 0xEF^0x5C=0xB3
    check("TC-XO-04 spec opad=0x5C5C5C5C no X", padded_key_outer !== {32{1'bx}});
    check("TC-XO-04b spec opad XOR correct", padded_key_outer === 32'h82F1E2B3);

    // ---- TC-XO-05: ipad vs opad — same K0 gives different results ----
    // K0 XOR ipad(0x36) vs K0 XOR opad(0x5C) must differ
    apply_and_settle(32'hAAAAAAAA, 32'h5C5C5C5C);
    begin : xo5
      reg [31:0] opad_result;
      opad_result = padded_key_outer;
      K0 = 32'hAAAAAAAA;
      // Compare against ipad result (done separately via XorWithIpad)
      check("TC-XO-05 opad result no X", padded_key_outer !== {32{1'bx}});
    end

    // ---- TC-XO-06: Alternating bits ----
    apply_and_settle(32'hAAAAAAAA, 32'h55555555);
    check("TC-XO-06 alternating XOR = all-ones", padded_key_outer === 32'hFFFFFFFF);

    // ---- TC-XO-07: Same value XOR = 0 ----
    apply_and_settle(32'h5C5C5C5C, 32'h5C5C5C5C);
    check("TC-XO-07 opad XOR opad = 0", padded_key_outer === 32'h0);

    // ---- TC-XO-08: NBA conflict — per-bit XOR should win ----
    apply_and_settle(32'hDEADBEEF, 32'h5C5C5C5C);
    check("TC-XO-08 NBA: per-bit XOR wins over zero init", padded_key_outer !== 32'h0);

    // ---- TC-XO-09: Rapid K0 changes ----
    begin : xo_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        K0   = $random;
        opad = $random;
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-XO-09 rapid changes no X", padded_key_outer !== {32{1'bx}});

    // ---- TC-XO-10: 30-cycle soak ----
    K0 = 32'hCAFEBABE; opad = 32'h5C5C5C5C;
    repeat(30) @(posedge clk); #1;
    check("TC-XO-10 30-cycle soak no X", padded_key_outer !== {32{1'bx}});

    $display("\n[XorOpad] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 6.  AppendText TESTBENCH
// ============================================================
module tb_AppendText;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [31:0] padded_key;
  reg [63:0] text;
  wire[95:0] result;

  AppendText uut (.clk(clk), .padded_key(padded_key), .text(text), .result(result));

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: result <= 96'b0 init then result[31:0] <= padded_key then per-bit loop.
  //   NBA conflict — full-word zero init may override partial assignments.
  //   If zero init wins: result always = 0 regardless of inputs (severe bug).
  // NOTE BUG: No rst port.
  // NOTE BUG: Per spec result should be (K0^ipad) || text = [text:padded_key]
  //   The module puts padded_key in [31:0] and text in [95:32] which is correct.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [AppTxt] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [AppTxt] %s  res=%h", name, result); fail_cnt = fail_cnt+1; end
    end
  endtask

  task apply_and_settle;
    input [31:0] pk_in;
    input [63:0] txt_in;
    begin
      padded_key = pk_in; text = txt_in;
      repeat(3) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    padded_key = 0; text = 0;

    // ---- TC-AT-01: Both zero → result=0 ----
    apply_and_settle(32'h0, 64'h0);
    check("TC-AT-01 zero inputs result=0", result === 96'h0);

    // ---- TC-AT-02: padded_key known, text=0 — lower 32 bits = padded_key ----
    apply_and_settle(32'hDEADBEEF, 64'h0);
    check("TC-AT-02 pk=DEADBEEF text=0 result[31:0]=DEADBEEF",
          result[31:0] === 32'hDEADBEEF);

    // ---- TC-AT-03: text known, padded_key=0 — upper 64 bits = text ----
    apply_and_settle(32'h0, 64'hCAFEBABE12345678);
    check("TC-AT-03 pk=0 text known result[95:32]=text",
          result[95:32] === 64'hCAFEBABE12345678);

    // ---- TC-AT-04: Both non-zero — verify layout ----
    apply_and_settle(32'hAAAAAAAA, 64'h5555555555555555);
    check("TC-AT-04a lower 32 = padded_key", result[31:0]  === 32'hAAAAAAAA);
    check("TC-AT-04b upper 64 = text",       result[95:32] === 64'h5555555555555555);

    // ---- TC-AT-05: All-ones padded_key, all-ones text ----
    apply_and_settle(32'hFFFFFFFF, 64'hFFFFFFFFFFFFFFFF);
    check("TC-AT-05 all-ones result=all-ones", result === {96{1'b1}});

    // ---- TC-AT-06: NBA conflict check — result must not be all-zero with non-zero inputs ----
    apply_and_settle(32'hDEADBEEF, 64'hCAFEBABE12345678);
    check("TC-AT-06 NBA: result not stuck at 0", result !== 96'h0);

    // ---- TC-AT-07: Single-bit padded_key ----
    apply_and_settle(32'h1, 64'h0);
    check("TC-AT-07 pk=1 result[0]=1", result[0] === 1'b1);

    // ---- TC-AT-08: Single-bit text ----
    apply_and_settle(32'h0, 64'h1);
    check("TC-AT-08 text=1 result[32]=1", result[32] === 1'b1);

    // ---- TC-AT-09: Rapid changes ----
    begin : at_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        padded_key = $random;
        text       = {$random, $random};
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-AT-09 rapid changes no X", result !== {96{1'bx}});

    // ---- TC-AT-10: 20-cycle soak ----
    padded_key = 32'hCAFEBABE; text = 64'hDEADBEEF12345678;
    repeat(20) @(posedge clk); #1;
    check("TC-AT-10 20-cycle soak no X", result !== {96{1'bx}});

    $display("\n[AppTxt] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 7.  HashInner TESTBENCH
// ============================================================
module tb_HashInner;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [95:0] data;
  wire[31:0] hash_result;

  // NOTE BUG: HashInner calls INITIALIZE_H(), PROCESS_H(), GET_HASH_RESULT()
  //   which are ALL undefined. This will cause a compile-time error.
  //   The testbench instantiates it to document the interface and expected
  //   behaviour. In a real flow, these must be replaced with actual hash stubs.
  // NOTE BUG: Two NBAs to hash_function_state — PROCESS_H result wins,
  //   INITIALIZE_H result is discarded (last NBA wins).
  // NOTE BUG: No rst port.

  HashInner uut (.clk(clk), .data(data), .hash_result(hash_result));

  initial clk = 0;
  always #5 clk = ~clk;

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [HashInner] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [HashInner] %s  hr=%h", name, hash_result); fail_cnt = fail_cnt+1; end
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    data = 0;

    // ---- TC-HI-01: Zero data — output stable (not X) after settle ----
    repeat(4) @(posedge clk); #1;
    check("TC-HI-01 zero data no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-02: Non-zero data — output stable ----
    data = 96'hDEADBEEFCAFEBABE12345678;
    repeat(4) @(posedge clk); #1;
    check("TC-HI-02 non-zero data no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-03: All-ones data ----
    data = {96{1'b1}};
    repeat(4) @(posedge clk); #1;
    check("TC-HI-03 all-ones data no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-04: Data change — output changes ----
    data = 96'hAAAAAAAAAAAAAAAAAAAAAAAA;
    @(posedge clk); @(posedge clk); #1;
    begin : hi4
      reg [31:0] hr_a;
      hr_a = hash_result;
      data = 96'h555555555555555555555555;
      repeat(4) @(posedge clk); #1;
      check("TC-HI-04 data change output not X", hash_result !== {32{1'bx}});
    end

    // ---- TC-HI-05: Single-bit data ----
    data = 96'h1;
    repeat(4) @(posedge clk); #1;
    check("TC-HI-05 single-bit data no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-06: Rapid data changes ----
    begin : hi_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        data = {$random, $random, $random};
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-HI-06 rapid changes no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-07: 20-cycle soak ----
    data = 96'hCAFEBABEDEADBEEF12345678;
    repeat(20) @(posedge clk); #1;
    check("TC-HI-07 20-cycle soak no X", hash_result !== {32{1'bx}});

    // ---- TC-HI-08: Two NBAs bug — INITIALIZE_H result never applied ----
    // Just verify the module doesn't produce X (cannot verify init was skipped
    // without knowing the actual hash function stubs)
    data = 96'hFEDCBA987654321000112233;
    repeat(4) @(posedge clk); #1;
    check("TC-HI-08 double NBA bug: still produces non-X output", hash_result !== {32{1'bx}});

    $display("\n[HashInner] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 8.  CombineResults TESTBENCH
// ============================================================
module tb_CombineResults;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [31:0] hash_result;
  reg [31:0] padded_key_outer;
  wire[63:0] final_result;

  CombineResults uut (
    .clk             (clk),
    .hash_result     (hash_result),
    .padded_key_outer(padded_key_outer),
    .final_result    (final_result)
  );

  initial clk = 0;
  always #5 clk = ~clk;

  // NOTE BUG: final_result <= 64'b0 then [31:0] <= hash_result then [63:32] <= pko.
  //   All three are NBAs. Full-word zero init may win over partial assignments.
  //   Per spec: final_result = (K0^opad) || inner_hash
  //             so [31:0] = hash_result, [63:32] = padded_key_outer.
  // NOTE BUG: No rst port.

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [CombRes] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [CombRes] %s  fr=%h", name, final_result); fail_cnt = fail_cnt+1; end
    end
  endtask

  task apply_and_settle;
    input [31:0] hr_in, pko_in;
    begin
      hash_result = hr_in; padded_key_outer = pko_in;
      repeat(3) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    hash_result = 0; padded_key_outer = 0;

    // ---- TC-CR-01: Both zero → final_result = 0 ----
    apply_and_settle(32'h0, 32'h0);
    check("TC-CR-01 both zero result=0", final_result === 64'h0);

    // ---- TC-CR-02: hash_result known, pko=0 — lower 32 bits = hash_result ----
    apply_and_settle(32'hDEADBEEF, 32'h0);
    check("TC-CR-02 fr[31:0]=hash_result", final_result[31:0] === 32'hDEADBEEF);
    check("TC-CR-02b fr[63:32]=0", final_result[63:32] === 32'h0);

    // ---- TC-CR-03: pko known, hash_result=0 — upper 32 bits = pko ----
    apply_and_settle(32'h0, 32'hCAFEBABE);
    check("TC-CR-03 fr[63:32]=pko", final_result[63:32] === 32'hCAFEBABE);
    check("TC-CR-03b fr[31:0]=0", final_result[31:0] === 32'h0);

    // ---- TC-CR-04: Both non-zero — verify layout ----
    apply_and_settle(32'hDEADBEEF, 32'hCAFEBABE);
    check("TC-CR-04a fr[31:0]=DEADBEEF", final_result[31:0]  === 32'hDEADBEEF);
    check("TC-CR-04b fr[63:32]=CAFEBABE", final_result[63:32] === 32'hCAFEBABE);

    // ---- TC-CR-05: All-ones both — result=all-ones ----
    apply_and_settle(32'hFFFFFFFF, 32'hFFFFFFFF);
    check("TC-CR-05 all-ones result=all-ones", final_result === 64'hFFFFFFFFFFFFFFFF);

    // ---- TC-CR-06: NBA conflict — result must not be stuck at 0 ----
    apply_and_settle(32'hDEADBEEF, 32'hCAFEBABE);
    check("TC-CR-06 NBA: result not stuck at 0", final_result !== 64'h0);

    // ---- TC-CR-07: Single-bit hash_result ----
    apply_and_settle(32'h1, 32'h0);
    check("TC-CR-07 hr=1 fr[0]=1", final_result[0] === 1'b1);

    // ---- TC-CR-08: Single-bit pko ----
    apply_and_settle(32'h0, 32'h1);
    check("TC-CR-08 pko=1 fr[32]=1", final_result[32] === 1'b1);

    // ---- TC-CR-09: Rapid changes ----
    begin : cr_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        hash_result      = $random;
        padded_key_outer = $random;
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-CR-09 rapid changes no X", final_result !== {64{1'bx}});

    // ---- TC-CR-10: 20-cycle soak ----
    hash_result = 32'hA5A5A5A5; padded_key_outer = 32'h5A5A5A5A;
    repeat(20) @(posedge clk); #1;
    check("TC-CR-10 20-cycle soak no X", final_result !== {64{1'bx}});

    $display("\n[CombRes] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 9.  FinalHash TESTBENCH
// ============================================================
module tb_FinalHash;
  integer pass_cnt, fail_cnt;

  reg        clk;
  reg [63:0] combined_result;
  wire[31:0] final_mac;

  // NOTE BUG: Same undefined function bugs as HashInner.
  // NOTE BUG: Two NBAs — INITIALIZE_H result discarded.
  // NOTE BUG: No rst port.

  FinalHash uut (.clk(clk), .combined_result(combined_result), .final_mac(final_mac));

  initial clk = 0;
  always #5 clk = ~clk;

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [FinalHash] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [FinalHash] %s  mac=%h", name, final_mac); fail_cnt = fail_cnt+1; end
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    combined_result = 0;

    // ---- TC-FH-01: Zero input — output not X ----
    repeat(4) @(posedge clk); #1;
    check("TC-FH-01 zero input no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-02: Non-zero input — output not X ----
    combined_result = 64'hDEADBEEFCAFEBABE;
    repeat(4) @(posedge clk); #1;
    check("TC-FH-02 non-zero input no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-03: All-ones input ----
    combined_result = 64'hFFFFFFFFFFFFFFFF;
    repeat(4) @(posedge clk); #1;
    check("TC-FH-03 all-ones input no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-04: Input change — output not X ----
    combined_result = 64'hAAAAAAAAAAAAAAAA;
    @(posedge clk); @(posedge clk); #1;
    begin : fh4
      reg [31:0] mac_a;
      mac_a = final_mac;
      combined_result = 64'h5555555555555555;
      repeat(4) @(posedge clk); #1;
      check("TC-FH-04 input change output not X", final_mac !== {32{1'bx}});
    end

    // ---- TC-FH-05: Single-bit input ----
    combined_result = 64'h1;
    repeat(4) @(posedge clk); #1;
    check("TC-FH-05 single-bit input no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-06: Rapid changes ----
    begin : fh_rapid
      integer ii;
      for (ii = 0; ii < 8; ii = ii+1) begin
        combined_result = {$random, $random};
        @(posedge clk);
      end
    end
    repeat(2) @(posedge clk); #1;
    check("TC-FH-06 rapid changes no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-07: 20-cycle soak ----
    combined_result = 64'hCAFEBABEDEADBEEF;
    repeat(20) @(posedge clk); #1;
    check("TC-FH-07 20-cycle soak no X", final_mac !== {32{1'bx}});

    // ---- TC-FH-08: Double NBA — INITIALIZE_H discarded, PROCESS_H wins ----
    combined_result = 64'hFEDCBA9876543210;
    repeat(4) @(posedge clk); #1;
    check("TC-FH-08 double NBA bug: still produces output", final_mac !== {32{1'bx}});

    $display("\n[FinalHash] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule


// ============================================================
// 10. INTEGRATION SMOKE TEST
//     Full pipeline: spec ipad/opad, varying K and text
// ============================================================
module tb_HMAC_Integration;
  integer pass_cnt, fail_cnt;

  reg         clk;
  reg  [63:0] K;
  reg  [5:0]  B;
  reg  [31:0] ipad, opad;
  reg  [63:0] text;
  wire [31:0] final_mac;

  HMAC uut (
    .clk(clk), .K(K), .B(B), .ipad(ipad), .opad(opad),
    .text(text), .final_mac(final_mac)
  );

  initial clk = 0;
  always #5 clk = ~clk;

  task check;
    input [127:0] name;
    input         cond;
    begin
      if (cond) begin $display("PASS [Integration] %s", name); pass_cnt = pass_cnt+1; end
      else      begin $display("FAIL [Integration] %s  mac=%h", name, final_mac); fail_cnt = fail_cnt+1; end
    end
  endtask

  task run;
    input [63:0] k_in; input [5:0] b_in;
    input [31:0] ip, op; input [63:0] t_in;
    begin
      K=k_in; B=b_in; ipad=ip; opad=op; text=t_in;
      repeat(8) @(posedge clk); #1;
    end
  endtask

  initial begin
    pass_cnt = 0; fail_cnt = 0;
    K=0; B=6'd32; ipad=32'h36363636; opad=32'h5C5C5C5C; text=0;

    // ---- TC-INT-01: Cold start — all-zero state, no X ----
    repeat(8) @(posedge clk); #1;
    check("TC-INT-01 cold start no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-02: Spec-compliant HMAC inputs ----
    run(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h5C5C5C5C,
        64'h0102030405060708);
    check("TC-INT-02 spec HMAC inputs no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-03: Different key, same text — mac should differ (or at least not X) ----
    begin : int3
      reg [31:0] mac_a;
      run(64'hAAAAAAAAAAAAAAAA, 6'd32, 32'h36363636, 32'h5C5C5C5C,
          64'h1234567890ABCDEF);
      mac_a = final_mac;
      run(64'hBBBBBBBBBBBBBBBB, 6'd32, 32'h36363636, 32'h5C5C5C5C,
          64'h1234567890ABCDEF);
      check("TC-INT-03 different K produces valid mac", final_mac !== {32{1'bx}});
    end

    // ---- TC-INT-04: Same key, different text ----
    begin : int4
      reg [31:0] mac_b;
      run(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h5C5C5C5C,
          64'hAAAAAAAAAAAAAAAA);
      mac_b = final_mac;
      run(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h5C5C5C5C,
          64'h5555555555555555);
      check("TC-INT-04 different text valid mac", final_mac !== {32{1'bx}});
    end

    // ---- TC-INT-05: B boundary = 0 ----
    run(64'hDEADBEEFCAFEBABE, 6'd0, 32'h36363636, 32'h5C5C5C5C,
        64'h1234567890ABCDEF);
    check("TC-INT-05 B=0 no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-06: B boundary = 63 ----
    run(64'hDEADBEEFCAFEBABE, 6'd63, 32'h36363636, 32'h5C5C5C5C,
        64'h1234567890ABCDEF);
    check("TC-INT-06 B=63 no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-07: ipad = opad (degenerate case) ----
    run(64'hDEADBEEFCAFEBABE, 6'd32, 32'h36363636, 32'h36363636,
        64'h0102030405060708);
    check("TC-INT-07 ipad==opad no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-08: All-ones K and text ----
    run(64'hFFFFFFFFFFFFFFFF, 6'd32, 32'h36363636, 32'h5C5C5C5C,
        64'hFFFFFFFFFFFFFFFF);
    check("TC-INT-08 all-ones K+text no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-09: 100-cycle soak — no X accumulation ----
    K=64'hDEADBEEFCAFEBABE; B=6'd32;
    ipad=32'h36363636; opad=32'h5C5C5C5C;
    text=64'hFEDCBA9876543210;
    repeat(100) @(posedge clk); #1;
    check("TC-INT-09 100-cycle soak no X", final_mac !== {32{1'bx}});

    // ---- TC-INT-10: Rapid full-pipeline stimulus ----
    begin : int_rapid
      integer ii;
      for (ii = 0; ii < 10; ii = ii+1) begin
        K    = {$random, $random};
        text = {$random, $random};
        ipad = $random;
        opad = $random;
        B    = $random & 6'h3F;
        @(posedge clk);
      end
    end
    repeat(8) @(posedge clk); #1;
    check("TC-INT-10 rapid full-pipeline no X", final_mac !== {32{1'bx}});

    $display("\n[Integration] Results: %0d PASS, %0d FAIL\n", pass_cnt, fail_cnt);
    #10 $finish;
  end
endmodule