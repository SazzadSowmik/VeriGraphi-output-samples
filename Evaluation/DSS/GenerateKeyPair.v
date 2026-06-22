module GenerateKeyPair (
  input wire [12:0] key_size,
  input wire [1:0] algorithm,
  output reg [4096:0] private_key,
  output reg [4096:0] public_key,
  input wire clk,
  input wire rst
);

  localparam RSA   = 2'b00;
  localparam ECDSA = 2'b01;
  localparam EdDSA = 2'b10;

  reg [4096:0] random_number;
  reg [4096:0] modulus;
  reg [31:0]   public_exponent;
  reg [255:0]  curve_point;
  reg          valid_key_size;

  function [4096:0] RANDOM_NUMBER_GENERATOR;
    input [12:0] size;
    reg [4096:0] tmp;
    integer i;
    begin
      tmp = 4097'b0;
      tmp[12:0] = size;
      for (i = 13; i + 12 < 4097; i = i + 13) begin
          tmp[i +: 13] = size ^ i[12:0];
      end
      if (tmp == 0)
        tmp = 4097'h1;
      RANDOM_NUMBER_GENERATOR = tmp;
    end
  endfunction

  function [4096:0] COMPUTE_MODULUS;
    input [4096:0] random_num;
    begin
      COMPUTE_MODULUS = random_num ^ 4097'h10001;
    end
  endfunction

  function [255:0] COMPUTE_ECDSA_PUBLIC_KEY;
    input [4096:0] random_num;
    begin
      COMPUTE_ECDSA_PUBLIC_KEY = random_num[255:0] ^ 256'hA5A5A5A5;
    end
  endfunction

  function [255:0] COMPUTE_EDDSA_PUBLIC_KEY;
    input [4096:0] random_num;
    begin
      COMPUTE_EDDSA_PUBLIC_KEY = random_num[255:0] ^ 256'h5A5A5A5A;
    end
  endfunction

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      private_key     <= 4097'b0;
      public_key      <= 4097'b0;
      random_number   <= 4097'b0;
      modulus         <= 4097'b0;
      public_exponent <= 32'b0;
      curve_point     <= 256'b0;
      valid_key_size  <= 1'b0;
    end else begin
      valid_key_size <= (key_size >= 13'd16) && (key_size <= 13'd4096);

      if ((key_size >= 13'd16) && (key_size <= 13'd4096)) begin
        random_number <= RANDOM_NUMBER_GENERATOR(key_size);
        private_key   <= RANDOM_NUMBER_GENERATOR(key_size);

        case (algorithm)
          RSA: begin
            modulus         <= COMPUTE_MODULUS(RANDOM_NUMBER_GENERATOR(key_size));
            public_exponent <= 32'd65537;
            public_key      <= COMPUTE_MODULUS(RANDOM_NUMBER_GENERATOR(key_size));
            public_key[31:0] <= 32'd65537;
          end

          ECDSA: begin
            curve_point <= COMPUTE_ECDSA_PUBLIC_KEY(RANDOM_NUMBER_GENERATOR(key_size));
            public_key  <= {{(4097-256){1'b0}}, COMPUTE_ECDSA_PUBLIC_KEY(RANDOM_NUMBER_GENERATOR(key_size))};
          end

          EdDSA: begin
            curve_point <= COMPUTE_EDDSA_PUBLIC_KEY(RANDOM_NUMBER_GENERATOR(key_size));
            public_key  <= {{(4097-256){1'b0}}, COMPUTE_EDDSA_PUBLIC_KEY(RANDOM_NUMBER_GENERATOR(key_size))};
          end

          default: begin
            public_key <= 4097'b0;
          end
        endcase
      end else begin
        private_key     <= 4097'b0;
        public_key      <= 4097'b0;
        random_number   <= 4097'b0;
        modulus         <= 4097'b0;
        public_exponent <= 32'b0;
        curve_point     <= 256'b0;
      end
    end
  end

endmodule