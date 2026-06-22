module HMAC(
    input wire clk,
    input wire [63:0] K,
    input wire [5:0] B,
    input wire [31:0] ipad,
    input wire [31:0] opad,
    input wire [63:0] text,
    output wire [31:0] final_mac
);

    wire [31:0] K0;
    wire [63:0] K0_pad;
    wire [31:0] padded_key;
    wire [95:0] result;
    wire [31:0] hash_result;
    wire [31:0] padded_key_outer;
    wire [63:0] final_result;

    DetermineK0 u_detK0 (
        .clk(clk),
        .K(K),
        .K0(K0)
    );

    PadKey u_padKey (
        .clk(clk),
        .K(K),
        .B(B),
        .K0(K0_pad)
    );

    XorWithIpad u_xorIpad (
        .clk(clk),
        .K0(K0),
        .ipad(ipad),
        .padded_key(padded_key)
    );

    AppendText u_appendText (
        .clk(clk),
        .padded_key(padded_key),
        .text(text),
        .result(result)
    );

    HashInner u_hashInner (
        .clk(clk),
        .data(result),
        .hash_result(hash_result)
    );

    XorWithOpad u_xorOpad (
        .clk(clk),
        .K0(K0),
        .opad(opad),
        .padded_key_outer(padded_key_outer)
    );

    CombineResults u_combineResults (
        .clk(clk),
        .hash_result(hash_result),
        .padded_key_outer(padded_key_outer),
        .final_result(final_result)
    );

    FinalHash u_finalHash (
        .clk(clk),
        .combined_result(final_result),
        .final_mac(final_mac)
    );

endmodule