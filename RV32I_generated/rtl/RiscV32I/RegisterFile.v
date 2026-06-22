module RegisterFile (
  input  [4:0] read_addr1,
  input  [4:0] read_addr2,
  input  [4:0] write_addr,
  input  [31:0] write_data,
  input  [0:0] write_enable,
  input  clk,
  output reg [31:0] read_data1,
  output reg [31:0] read_data2,
  output reg [31:0] pc
);

  reg [31:0] registers [31:0];

  integer i;
  localparam ZERO_REG = 5'b00000;

  always @(posedge clk) begin
    if (write_enable) begin
      if (write_addr != ZERO_REG) begin
        registers[write_addr] <= write_data;
      end
    end
  end

  always @(*) begin
    if (read_addr1 == ZERO_REG) begin
      read_data1 = 32'b0;
    end else begin
      read_data1 = registers[read_addr1];
    end

    if (read_addr2 == ZERO_REG) begin
      read_data2 = 32'b0;
    end else begin
      read_data2 = registers[read_addr2];
    end
  end

  always @(posedge clk) begin
    pc <= pc; // Assuming pc is updated elsewhere or needs to be driven
  end

endmodule