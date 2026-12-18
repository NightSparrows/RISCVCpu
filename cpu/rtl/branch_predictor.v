module branch_predictor (
    input wire [31:0] pc,
    input wire [31:0] instruction,

    output wire [31:0] predicted_next_pc
);

  wire [6:0] opcode = instruction[6:0];

  wire [31:0] b_imm = {
    {19{instruction[31]}},
    instruction[31],
    instruction[7],
    instruction[30:25],
    instruction[11:8],
    1'b0
  };

  wire [31:0] j_imm = {
    {11{instruction[31]}},
    instruction[31],
    instruction[19:12],
    instruction[20],
    instruction[30:21],
    1'b0
  };

  assign predicted_next_pc =
        (opcode == 7'b1101111) ? pc + j_imm :
        (opcode == 7'b1100011 && instruction[31]) ? pc + b_imm :
        pc + 32'd4;

endmodule
