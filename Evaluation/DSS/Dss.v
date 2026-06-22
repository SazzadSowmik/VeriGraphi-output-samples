module Dss (
  input wire clk,
  input wire rst,
  output wire [1:0] is_assured
);

  reg [7:0]   stim_ctr;
  reg [255:0] message_reg;
  reg [255:0] public_key_reg;
  reg [255:0] domain_parameters_reg;
  reg [1:0]   signatory_assurances_reg;
  reg [1:0]   verifier_assurances_reg;

  wire [255:0] hash_value;
  wire [1:0]   assurance_eval_raw;

  assign is_assured = rst ? 2'b00 : {
    assurance_eval_raw[1] ^ hash_value[1] ^ public_key_reg[1],
    assurance_eval_raw[0] ^ hash_value[0] ^ domain_parameters_reg[0]
  };

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      stim_ctr                 <= 8'h00;
      message_reg              <= 256'h1;
      public_key_reg           <= 256'hA5;
      domain_parameters_reg    <= 256'h11;
      signatory_assurances_reg <= 2'b00;
      verifier_assurances_reg  <= 2'b00;
    end else begin
      stim_ctr <= stim_ctr + 8'h1;

      message_reg <= {
        message_reg[254:0],
        message_reg[255] ^ message_reg[21] ^ message_reg[1] ^ message_reg[0]
      };

      public_key_reg <= public_key_reg ^ {
        248'h0,
        stim_ctr
      };

      domain_parameters_reg <= {
        domain_parameters_reg[254:0],
        domain_parameters_reg[255] ^ domain_parameters_reg[5] ^ stim_ctr[0] ^ 1'b1
      };

      signatory_assurances_reg <= {
        hash_value[3] ^ stim_ctr[1],
        hash_value[0] ^ stim_ctr[0]
      };

      verifier_assurances_reg <= {
        hash_value[5] ^ stim_ctr[3],
        hash_value[2] ^ stim_ctr[2]
      };
    end
  end

  HashMessage u_HashMessage (
    .message(message_reg),
    .hash_value(hash_value),
    .clk(clk),
    .rst(rst)
  );

  AssuranceEvaluation u_AssuranceEvaluation (
    .signatory_assurances(signatory_assurances_reg),
    .verifier_assurances(verifier_assurances_reg),
    .public_key(public_key_reg),
    .domain_parameters(domain_parameters_reg),
    .is_assured(assurance_eval_raw),
    .clk(clk),
    .rst(rst)
  );

endmodule
