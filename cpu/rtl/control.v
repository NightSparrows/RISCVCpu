
// ADD, SUB用funct7區分
// 用來決定ALU等要做啥操作
module control (
    input wire [6:0] opcode,
    input wire [2:0] funct3,
    input wire [6:0] funct7,

	// alu的operation
	output wire [3:0] alu_op,
	// alu 第2個輸入是誰 0 register, 1 immediate
	output wire alu_src,
	output wire write_enable,
	// register 寫入來源 0 alu, 1, memory
	output wire mem_to_reg,

	// 是否write指令結果 to mem
	output wire mem_write,

	// branch command
	output wire branch,
	output wire branch_ne,

	// is jump command
	output wire jump,
	// use register to jump instead of pc
	output wire jump_reg,

	output wire [1:0] alu_src_a
);

	wire is_op = opcode == 7'b0110011 &&
	(
		funct7 == 7'b0000000 ||
		(funct7 == 7'b0100000 &&
		(funct3 == 3'b000 || funct3 == 3'b101))
	);

	wire is_op_imm = opcode == 7'b0010011 &&
	(
		(funct3 != 3'b001 && funct3 != 3'b101) ||
		funct7 == 7'b0000000 ||
		(funct3 == 3'b101 && funct7 == 7'b0100000)
	);
	wire is_load = opcode == 7'b0000011 &&
		(funct3 == 3'b000 ||
		funct3 == 3'b001 ||
		funct3 == 3'b010 ||
		funct3 == 3'b100 ||
		funct3 == 3'b101);

	wire is_store = opcode == 7'b0100011 &&
		(funct3 == 3'b000 ||
		funct3 == 3'b001 ||
		funct3 == 3'b010);

	wire is_jal = opcode == 7'b1101111;

	wire is_jalr = opcode == 7'b1100111 && funct3 == 3'b000;

	wire is_lui = opcode == 7'b0110111;
	wire is_auipc = opcode == 7'b0010111;

	assign alu_op = 
		is_op ? {funct7[5], funct3} :
		is_op_imm ? {(funct3 == 3'b101 && funct7[5]), funct3} :
			4'b0000;

	// 0 = register, 1 = other
	assign alu_src = 
		is_op_imm || is_load || is_store || 
		is_jalr || is_lui || is_auipc;

	// 會不會寫入
	assign write_enable = 
		is_op || is_op_imm || is_load ||
		is_jal || is_jalr || is_lui || is_auipc;

	assign mem_to_reg = is_load;

	assign mem_write = is_store;

	// RISCV branch reserve 010, 011
	wire branch_valid =
		funct3 == 3'b000 ||
		funct3 == 3'b001 ||
		funct3[2];

	assign branch = opcode == 7'b1100011 && branch_valid;

	assign jump = is_jal;

	assign jump_reg = is_jalr;

	assign alu_src_a = is_lui ? 2'd1 :
			   is_auipc ? 2'd2 :
			   	      2'd0;


endmodule