module MemoryInterface (
  /* verilator lint_off UNUSEDSIGNAL */
  input  [31:0] address,
  input  [31:0] data_in,
  input  [4:0] rs1,
  input  [4:0] rs2,
  input  [6:0] opcode,
  /* verilator lint_on UNUSEDSIGNAL */
  input  [0:0] load_store,
  input  [1:0] width,
  input  [0:0] exception,
  input  clk,
  output reg [31:0] data_out,
  output reg [0:0] exception_out
);

  /* verilator lint_off UNUSEDSIGNAL */
  reg [31:0] effective_address;  // Calculated effective address
  /* verilator lint_on UNUSEDSIGNAL */
  reg [31:0] memory_data;        // Data read from memory
  reg [31:0] memory [0:1023];    // Example memory array
  reg [31:0] offset;             // Offset derived from opcode

  always @(posedge clk) begin
    exception_out <= 1'b0;  // Initialize exception output to no exception

    // Derive offset from opcode
    offset <= {24'b0, opcode[5:0], 2'b00};

    // FIX BUG-B11: use the externally-supplied address port
    // instead of the internal undriven registers[] array
    effective_address <= address;

    // Check alignment based on width
    if (load_store) begin  // Load operation
      case (width)
        2'b00: begin  // 32-bit access
          if (effective_address[1:0] != 2'b00) begin
            if (exception) begin
              exception_out <= 1'b1;
            end
          end else begin
            memory_data <= memory[effective_address];
            data_out    <= memory_data;
          end
        end
        2'b01: begin  // 16-bit access
          if (effective_address[1] != 1'b0) begin
            if (exception) begin
              exception_out <= 1'b1;
            end
          end else begin
            memory_data <= memory[effective_address];
            data_out    <= sign_extend(memory_data[15:0]);
          end
        end
        2'b10: begin  // 8-bit access
          memory_data <= memory[effective_address];
          data_out    <= {24'b0, memory_data[7:0]};
        end
        default: begin
          data_out <= 32'b0;
        end
      endcase
    end else begin  // Store operation
      case (width)
        2'b00: begin  // 32-bit access
          if (effective_address[1:0] != 2'b00) begin
            if (exception) begin
              exception_out <= 1'b1;
            end
          end else begin
            memory[effective_address] <= data_in;
          end
        end
        2'b01: begin  // 16-bit access
          if (effective_address[1] != 1'b0) begin
            if (exception) begin
              exception_out <= 1'b1;
            end
          end else begin
            memory[effective_address] <= {16'b0, data_in[15:0]};
          end
        end
        2'b10: begin  // 8-bit access
          memory[effective_address] <= {24'b0, data_in[7:0]};
        end
        default: begin
        end
      endcase
    end
  end

  function [31:0] sign_extend;
    input [15:0] data;
    begin
      sign_extend = { {16{data[15]}}, data };
    end
  endfunction

endmodule
