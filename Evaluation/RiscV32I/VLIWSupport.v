module VLIWSupport (
  input  [127:0] vliw_instruction,
  input  [3:0] instruction_count,
  input  clk,
  output reg [127:0] execution_results,
  output reg [7:0] status_flags
);

  reg [31:0] operation_results [3:0];
  reg [3:0] operation_status [3:0];
  reg [31:0] operation;
  /* verilator lint_off UNDRIVEN */
  reg [31:0] memory [0:65535];
  /* verilator lint_on UNDRIVEN */
  integer i;

  always @(posedge clk) begin
    execution_results <= 128'b0;
    status_flags <= 8'b0;
    operation_results[0] <= 32'b0;
    operation_results[1] <= 32'b0;
    operation_results[2] <= 32'b0;
    operation_results[3] <= 32'b0;
    operation_status[0] <= 4'b0000;
    operation_status[1] <= 4'b0000;
    operation_status[2] <= 4'b0000;
    operation_status[3] <= 4'b0000;

    for (i = 0; i < 4; i = i + 1) begin
      if (i < instruction_count) begin
        /* verilator lint_off BLKSEQ */
        operation = vliw_instruction[(i * 32) +: 32];
        /* verilator lint_on BLKSEQ */

        case (operation[6:0])
          7'b0000000: begin
            // zero-extend 16-bit slices to 32 bits to fix WIDTHEXPAND
            operation_results[i] <= {16'b0, operation[31:16]} + {16'b0, operation[15:0]};
            operation_status[i] <= (({16'b0, operation[31:16]} + {16'b0, operation[15:0]}) == 32'b0) ? 4'b0001 : 4'b0000;
          end

          7'b0000001: begin
            operation_results[i] <= {16'b0, operation[31:16]} - {16'b0, operation[15:0]};
            operation_status[i] <= (({16'b0, operation[31:16]} - {16'b0, operation[15:0]}) == 32'b0) ? 4'b0001 : 4'b0000;
          end

          7'b0000010: begin
            operation_results[i] <= memory[operation[15:0]];
            operation_status[i] <= (memory[operation[15:0]] == 32'b0) ? 4'b0001 : 4'b0000;
          end

          default: begin
            operation_results[i] <= 32'b0;
            operation_status[i] <= 4'b0000;
          end
        endcase
      end
    end

    for (i = 0; i < 4; i = i + 1) begin
      if (i < instruction_count) begin
        execution_results[(i * 32) +: 32] <= operation_results[i];
        // zero-extend 4-bit operation_status to 8 bits to fix WIDTHEXPAND
        status_flags <= status_flags | {4'b0, operation_status[i]};
      end
    end
  end

endmodule
