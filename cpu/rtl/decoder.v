
// Decode instruction
module decoder (
	input wire [31:0] instruction,
	output wire [4:0] rs1,
	output wire [4:0] rs2,
	output wire [4:0] rd,

	output wire[6:0] opcode,
	output wire[2:0] funct3,
	output wire[6:0] funct7
);
	// RISCV 格式
	// https://docs.riscv.org/reference/isa/v20260120/unpriv/rv32.html

	// funct7 | rs2 | rs1 | funct3 | rd | opcode
	// 7	  | 5   | 5   | 3      | 5  | 7

	assign rs1 = instruction[19:15];
	assign rs2 = instruction[24:20];
	assign rd = instruction[11:7];

	assign opcode = instruction[6:0];
	assign funct3 = instruction[14:12];
	assign funct7 = instruction[31:25];

endmodule

