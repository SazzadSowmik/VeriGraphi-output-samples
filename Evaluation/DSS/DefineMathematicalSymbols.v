module DefineMathematicalSymbols (
  input  wire [31:0]  symbol_name,
  output reg  [255:0] symbol_definition,
  input  wire         clk,
  input  wire         rst
);
 
  localparam NUM_SYMBOLS = 256;
 
  reg [255:0] symbol_definitions [0:NUM_SYMBOLS-1];
  reg [7:0]   symbol_keys        [0:NUM_SYMBOLS-1];
  reg [255:0] temp_definition;
  reg         found;
 
  integer i;
 
  // BUG (previous fix): default_message was a reg driven by always @(*).
  // always @(*) builds its sensitivity list from signals READ inside it.
  // This block reads nothing, so iverilog gives it an empty sensitivity
  // list — it fires ZERO times after t=0, leaving default_message = X.
  // Every not-found lookup then propagated X to symbol_definition.
  //
  // FIX: use a localparam — a compile-time constant, always defined, never X.
  localparam [255:0] DEFAULT_MSG = "Symbol undefined";
 
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      for (i = 0; i < NUM_SYMBOLS; i = i + 1) begin
        symbol_keys[i]        = 8'b0;
        symbol_definitions[i] = "Undefined";
      end
      symbol_keys[0] <= "s"; symbol_definitions[0] <= "Standard deviation";
      symbol_keys[1] <= "u"; symbol_definitions[1] <= "Mean";
      symbol_definition <= 0;
 
    end else begin
 
      // FIX: use blocking assignments (=) so found and temp_definition
      //      are updated immediately and visible to the if/else below.
      temp_definition <= DEFAULT_MSG;
      found           <= 0;
 
      for (i = 0; i < NUM_SYMBOLS; i = i + 1) begin
        if (symbol_keys[i] == symbol_name[7:0]) begin
          temp_definition <= symbol_definitions[i];
          found           <= 1;
        end
      end
 
      if (found == 1)
        symbol_definition <= temp_definition;
      else
        symbol_definition <= DEFAULT_MSG;
 
    end
  end
 
endmodule