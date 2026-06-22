module AesCipher(
    input  wire [127:0] input_data,
    input  wire [255:0] key,
    input  wire [2:0]   Nk,
    input  wire [3:0]   Nr,
    input  wire         clk,
    output wire [127:0] output_data
);

wire [127:0] state_init;
wire [1407:0] key_schedule;
wire [127:0] round0_key;
wire [127:0] state_after_round0;
wire [127:0] state_after_rounds;

assign round0_key = key_schedule[1407:1280];

InitializeState u_init (
    .input_data(input_data),
    .clk       (clk),
    .state     (state_init)
);

KeyExpansion u_keyexp (
    .key(key),
    .Nk (Nk),
    .clk(clk),
    .w  (key_schedule)
);

AddRoundKey u_ark0 (
    .state       (state_init),
    .key_schedule(round0_key),
    .round       (2'b00),
    .clk         (clk),
    .state_out   (state_after_round0)
);

ExecuteRounds u_exec (
    .state    (state_after_round0),
    .w        (key_schedule),
    .Nr       (Nr),
    .clk      (clk),
    .state_out(state_after_rounds)
);

assign output_data = state_after_rounds;

endmodule
