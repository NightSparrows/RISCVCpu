module cpu (
	input wire clk,
	input wire reset,

	output wire [31:0] address,
	input wire [31:0] instruction,

	output wire [31:0] data_address,
	// 資料讀入
	input wire [31:0] data_read_data,

	output wire [31:0] data_write_data,
	output wire data_write_enable
);


    wire [4:0] rs1, rs2, rd;
    wire [6:0] opcode, funct7;
    wire [2:0] funct3;

    wire [31:0] rs1_data, rs2_data;
    wire [31:0] imm;


    wire [3:0] alu_op;
    wire alu_src;
    wire write_enable;
    wire mem_write;

    wire [31:0] alu_b;
    wire [31:0] result;

	wire mem_to_reg;
	wire [31:0] write_back_data;


	wire branch;
	wire branch_taken;

	wire jump;

    wire jump_reg;
    wire [31:0] next_address;
    // pc + 4 後的位置
    wire [31:0] pc_plus4;

    wire [1:0] alu_src_a;
    wire[31:0] alu_a;

    wire equal = rs1_data == rs2_data;

    wire less = funct3[1]
        ? (rs1_data < rs2_data)
        : ($signed(rs1_data) < $signed(rs2_data));

    wire branch_condition = funct3[2] ? less : equal;


	// clk ---|
	// 	  |-> [PC] -- address ->
	// reset -|
    pc u_pc (
        .clk(clk),
        .reset(reset),
        .next_address(next_address),
        .address(address)
    );

    decoder u_decoder (
        .instruction(instruction),
        .rs1(rs1),
        .rs2(rs2),
        .rd(rd),
        .opcode(opcode),
        .funct3(funct3),
        .funct7(funct7)
    );

    control u_control (
        .opcode(opcode),
        .funct3(funct3),
        .funct7(funct7),
        .alu_op(alu_op),
        .alu_src(alu_src),
        .write_enable(write_enable),
        .mem_to_reg(mem_to_reg),
        .mem_write(mem_write),
        .branch(branch),
        .jump(jump),
        .jump_reg(jump_reg),
        .alu_src_a(alu_src_a)
    );

    register_file u_regs (
        .clk(clk),
        .rs1(rs1),
        .rs2(rs2),
        .rs1_data(rs1_data),
        .rs2_data(rs2_data),
        .rd(rd),
        .write_data(write_back_data),
        .write_enable(write_enable && !reset)
    );

    imm_gen u_imm (
        .instruction(instruction),
        .imm(imm)
    );

    assign alu_b = alu_src ? imm : rs2_data;

    alu u_alu (
        .a(alu_a),
        .b(alu_b),
        .op(alu_op),
        .result(result)
    );

	assign data_address = result;

	assign write_back_data = 
		(jump || jump_reg) ? pc_plus4 :	
		mem_to_reg ? data_read_data : result;

	assign data_write_data = rs2_data;
	assign data_write_enable = mem_write && !reset;

	// branch logic
	assign branch_taken = jump || (branch && (branch_condition ^ funct3[0]));

    assign pc_plus4 = address + 32'd4;

    assign next_address = 
        jump_reg ? (result & 32'hfffffffe) :
        branch_taken ? (address + imm) :
                    pc_plus4;
    
    assign alu_a = (alu_src_a == 2'd1) ? 32'd0 :
                   (alu_src_a == 2'd2) ? address :
                                         rs1_data;

endmodule