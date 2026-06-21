module MemoryInterface (
  input  [31:0] address,
  input  [31:0] data_in,
  input  [4:0] rs1,
  input  [4:0] rs2,
  input  [6:0] opcode,
  input  [0:0] load_store,
  input  [1:0] width,
  input  [0:0] exception,
  input  clk,
  output reg [31:0] data_out,
  output reg [0:0] exception_out
);

  reg [31:0] effective_address;  // Calculated effective address
  reg [31:0] memory_data;        // Data read from memory
  reg [31:0] registers [0:31];   // Register array
  reg [31:0] memory [0:1023];    // Example memory array
  reg [31:0] offset;              // Offset derived from opcode

  always @(posedge clk) begin
    exception_out <= 1'b0;  // Initialize exception output to no exception

    // Derive offset from opcode (example implementation)
    offset <= {opcode[5:0], 2'b00}; // Example offset derivation

    // Calculate effective address
    effective_address <= registers[rs1] + offset;

    // Check alignment based on width
    if (load_store) begin  // Load operation
      case (width)
        2'b00: begin  // 32-bit access
          if (effective_address[1:0] != 2'b00) begin  // Check for misalignment
            if (exception) begin
              exception_out <= 1'b1;  // Set exception if handling is enabled
            end
          end else begin
            memory_data <= memory[effective_address];  // Read from memory
            data_out <= memory_data;  // Output data directly for 32-bit load
          end
        end
        2'b01: begin  // 16-bit access
          if (effective_address[1] != 1'b0) begin  // Check for misalignment
            if (exception) begin
              exception_out <= 1'b1;  // Set exception if handling is enabled
            end
          end else begin
            memory_data <= memory[effective_address];  // Read from memory
            data_out <= sign_extend(memory_data[15:0]);  // Sign-extend for 16-bit load
          end
        end
        2'b10: begin  // 8-bit access
          memory_data <= memory[effective_address];  // Read from memory
          data_out <= memory_data[7:0];  // Output lower byte for 8-bit load
        end
      endcase
    end else begin  // Store operation
      case (width)
        2'b00: begin  // 32-bit access
          if (effective_address[1:0] != 2'b00) begin  // Check for misalignment
            if (exception) begin
              exception_out <= 1'b1;  // Set exception if handling is enabled
            end
          end else begin
            memory[effective_address] <= data_in;  // Write data to memory
          end
        end
        2'b01: begin  // 16-bit access
          if (effective_address[1] != 1'b0) begin  // Check for misalignment
            if (exception) begin
              exception_out <= 1'b1;  // Set exception if handling is enabled
            end
          end else begin
            memory[effective_address] <= data_in[15:0];  // Write lower half for 16-bit store
          end
        end
        2'b10: begin  // 8-bit access
          memory[effective_address] <= data_in[7:0];  // Write lower byte for 8-bit store
        end
      endcase
    end
  end

  function [31:0] sign_extend;
    input [15:0] data;
    begin
      sign_extend = { {16{data[15]}}, data }; // Sign extend 16-bit to 32-bit
    end
  endfunction

endmodule