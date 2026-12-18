module cpu (
	input wire clk,
	input wire reset,

	output wire [31:0] address,
	input wire [31:0] instruction,

	output wire [31:0] data_address,
	// 資料讀入
	input wire [31:0] data_read_data,

	output wire [31:0] data_write_data,
	output wire data_write_enable,

    output wire [3:0] data_write_mask,

    output wire [1:0] env_event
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

    wire [4:0] byte_shift = {data_address[1:0], 3'b000};

    wire [31:0] load_shifted = data_read_data >> byte_shift;
    reg [31:0] load_data;

    wire[31:0] add_result;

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
        .result(result),
        .add_result(add_result)
    );

	assign data_address = add_result;

	assign write_back_data = 
		(jump || jump_reg) ? pc_plus4 :	
		mem_to_reg ? load_data : result;

	assign data_write_data = rs2_data << byte_shift;

    assign data_write_mask = 
        (funct3 == 3'b000) ? (4'b0001 << data_address[1:0]) :
        (funct3 == 3'b001) ? (4'b0011 << data_address[1:0]) :
        (funct3 == 3'b010) ? 4'b1111 : 4'b0000;

	assign data_write_enable = mem_write && !reset;

	// branch logic
	assign branch_taken = jump || (branch && (branch_condition ^ funct3[0]));

    assign pc_plus4 = address + 32'd4;

    assign next_address = 
        (env_event != 2'd0) ? address :
        jump_reg ? (result & 32'hfffffffe) :
        branch_taken ? (address + imm) :
                    pc_plus4;
    
    assign alu_a = (alu_src_a == 2'd1) ? 32'd0 :
                   (alu_src_a == 2'd2) ? address :
                                         rs1_data;


always @(*) begin
    case (funct3)
        3'b000: load_data = {{24{load_shifted[7]}},
                            load_shifted[7:0]};

        3'b001: load_data = {{16{load_shifted[15]}},
                            load_shifted[15:0]};

        3'b010: load_data = data_read_data;

        3'b100: load_data = {24'b0, load_shifted[7:0]};

        3'b101: load_data = {16'b0, load_shifted[15:0]};

        default: load_data = 32'd0;
    endcase
end

    // 0 normal, 1: ecall, 2: ebreak
    assign env_event =
        reset                           ? 2'd0 :
        (instruction == 32'h00000073)  ? 2'd1 :
        (instruction == 32'h00100073)  ? 2'd2 :
                                            2'd0;

endmodule