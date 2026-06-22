module RegisterFile (
  input  [4:0]  read_addr1,
  input  [4:0]  read_addr2,
  input  [4:0]  write_addr,
  input  [31:0] write_data,
  input  [0:0]  write_enable,
  input         clk,
  output reg [31:0] read_data1,
  output reg [31:0] read_data2,
  output reg [31:0] pc
);

  reg [31:0] registers [31:0];

  localparam ZERO_REG = 5'b00000;

  initial pc = 32'b0;  // FIX: initialise so it is never X

  always @(posedge clk) begin
    if (write_enable) begin
      if (write_addr != ZERO_REG)
        registers[write_addr] <= write_data;
    end
  end

  always @(*) begin
    read_data1 = (read_addr1 == ZERO_REG) ? 32'b0 : registers[read_addr1];
    read_data2 = (read_addr2 == ZERO_REG) ? 32'b0 : registers[read_addr2];
  end

endmodule
