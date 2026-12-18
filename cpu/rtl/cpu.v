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

    reg [4:0] rd;
    reg [2:0] funct3;

    reg [31:0] rs1_data, rs2_data, imm;

    reg [3:0] alu_op;
    reg [1:0] alu_src_a;
    reg alu_src;
    reg write_enable;

	reg mem_to_reg, mem_write;

	reg branch, jump, jump_reg;

    wire [31:0] alu_b;
    wire [31:0] result;

	wire [31:0] write_back_data;


	wire branch_taken;


    wire [31:0] next_address;
    // pc + 4 後的位置
    wire [31:0] pc_plus4;

    wire[31:0] alu_a;

    wire equal = rs1_data == rs2_data;

    wire less = funct3[1]
        ? (rs1_data < rs2_data)
        : ($signed(rs1_data) < $signed(rs2_data));

    wire branch_condition = funct3[2] ? less : equal;

    wire[31:0] add_result;


    // Pipeline register

    // IF | ID
    reg [31:0] id_pc;
    reg [31:0] id_instruction;
    reg id_valid;

    wire [4:0] id_rs1, id_rs2, id_rd;
    wire [6:0] id_opcode, id_funct7;
    wire [2:0] id_funct3;

    wire [31:0] id_rs1_data, id_rs2_data, id_imm;

    wire [3:0] id_alu_op;
    wire [1:0] id_alu_src_a;
    wire id_alu_src;
    wire id_write_enable;
    wire id_mem_to_reg, id_mem_write;
    wire id_branch, id_jump, id_jump_reg;

    // ID | EX
    reg [31:0] exec_pc;
    reg [31:0] exec_instruction;
    reg exec_valid;

    wire redirect;

    reg mem_valid;

    reg [31:0] mem_address;
    reg [31:0] mem_result;
    reg [31:0] mem_store_data;
    reg [4:0]  mem_rd;
    reg [2:0]  mem_funct3;

    reg mem_write_enable;
    reg mem_to_reg_r;
    reg mem_write_r;

    reg [1:0] mem_event;

    wire [31:0] load_data;

    wire id_uses_rs2 =
        id_opcode == 7'b0110011 ||
        id_opcode == 7'b0100011 ||
        id_opcode == 7'b1100011;


    wire id_uses_rs1 =
        id_uses_rs2 ||
        id_opcode == 7'b0010011 ||
        id_opcode == 7'b0000011 ||
        id_opcode == 7'b1100111;

    // forward

    wire [31:0] ex_forward_data =
        (jump || jump_reg) ? pc_plus4 : result;

    wire ex_forward_en =
        exec_valid && write_enable && rd != 5'd0;

    wire mem_forward_en =
        mem_valid && mem_write_enable && mem_rd != 5'd0;

    wire ex_hit_rs1 = ex_forward_en && id_uses_rs1 && id_rs1 == rd;
    wire ex_hit_rs2 = ex_forward_en && id_uses_rs2 && id_rs2 == rd;

    wire mem_hit_rs1 = mem_forward_en && id_uses_rs1 && id_rs1 == mem_rd;
    wire mem_hit_rs2 = mem_forward_en && id_uses_rs2 && id_rs2 == mem_rd;

    wire forward_en = exec_valid && write_enable && rd != 5'd0;
    wire forward_rs1 = forward_en && id_uses_rs1 && id_rs1 == rd;
    wire forward_rs2 = forward_en && id_uses_rs2 && id_rs2 == rd;

    // stall detection
    /*
     * Stall 時需要做到三件事：
     * - IF 的 PC 保持不變。
     * - IF/ID Register 保持不變。
     * - ID/EX Register 插入一個 Bubble。 
    */
    wire stall = id_valid && mem_to_reg && (ex_hit_rs1 || ex_hit_rs2); // 

    // ex -> mem
    wire [1:0] exec_event = 
        (reset || !exec_valid) ? 2'd0 :
        (exec_instruction == 32'h00000073) ? 2'd1 :
        (exec_instruction == 32'h00100073) ? 2'd2 :
                                        2'd0;

    load_store_unit u_lsu(
        .address(mem_address),
        .funct3(mem_funct3),
        .store_data(mem_store_data),
        .read_data(data_read_data),

        .write_data(data_write_data),
        .write_mask(data_write_mask),
        .load_data(load_data)
    );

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
        // input
        .instruction(id_instruction),

        // output
        .rs1(id_rs1),
        .rs2(id_rs2),
        .rd(id_rd),
        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7)
    );

    control u_control (
        // input
        .opcode(id_opcode),
        .funct3(id_funct3),
        .funct7(id_funct7),

        // output
        .alu_op(id_alu_op),
        .alu_src(id_alu_src),
        .alu_src_a(id_alu_src_a),
        .write_enable(id_write_enable),
        .mem_to_reg(id_mem_to_reg),
        .mem_write(id_mem_write),
        .branch(id_branch),
        .jump(id_jump),
        .jump_reg(id_jump_reg)
    );

    register_file u_regs (
        // input
        .clk(clk), // clock

        .rs1(id_rs1),
        .rs2(id_rs2),

        // output
        .rs1_data(id_rs1_data),
        .rs2_data(id_rs2_data),

        .rd(mem_rd),
        .write_enable(mem_valid && mem_write_enable && !reset),
        .write_data(write_back_data)
    );

    imm_gen u_imm (
        .instruction(id_instruction),
        .imm(id_imm)
    );

    assign alu_b = alu_src ? imm : rs2_data;

    alu u_alu (
        .a(alu_a),
        .b(alu_b),
        .op(alu_op),
        .result(result),
        .add_result(add_result)
    );

	assign data_address = mem_address;

	assign write_back_data = mem_to_reg_r ? load_data : mem_result;

	assign data_write_enable = mem_valid && mem_write_r && !reset;

	// branch logic
	assign branch_taken = jump || (branch && (branch_condition ^ funct3[0]));

    assign pc_plus4 = exec_pc + 32'd4;

    assign next_address = 
        (env_event != 2'd0 || exec_event != 2'd0) ? address :
        redirect ?
        (jump_reg ? (result & 32'hfffffffe) : (exec_pc + imm)) :
        stall ? address :
            (address + 32'd4);
    
    assign alu_a = (alu_src_a == 2'd1) ? 32'd0 :
                   (alu_src_a == 2'd2) ? exec_pc :
                                         rs1_data;

    // 0 normal, 1: ecall, 2: ebreak
    assign env_event =
        (reset || !mem_valid)         ? 2'd0 : mem_event;


    assign redirect = exec_valid && (jump_reg || branch_taken);


    always @(posedge clk) begin
        if (reset || redirect || exec_event != 2'd0) begin
            id_valid <= 1'b0;
            exec_valid <= 1'b0; // jump 了導致指令失效不能執行
        end
        else if (env_event == 2'd0) begin

            if (stall) begin
                exec_valid <= 1'b0;
            end
            else begin
                // IF -> ID
                id_pc <= address;
                id_instruction <= instruction;
                id_valid <= 1'b1;

                // ID -> EX
                exec_pc <= id_pc;
                exec_instruction <= id_instruction;
                exec_valid <= id_valid;

                rd <= id_rd;
                funct3 <= id_funct3;
                rs1_data <= ex_hit_rs1 ? ex_forward_data : 
                            mem_hit_rs1 ? write_back_data : id_rs1_data;
            
                rs2_data <= ex_hit_rs2 ? ex_forward_data :
                            mem_hit_rs2 ? write_back_data : id_rs2_data;
                imm <= id_imm;

                alu_op <= id_alu_op;
                alu_src <= id_alu_src;
                alu_src_a <= id_alu_src_a;
                write_enable <= id_write_enable;
                mem_to_reg <= id_mem_to_reg;
                mem_write <= id_mem_write;

                branch <= id_branch;
                jump <= id_jump;
                jump_reg <= id_jump_reg;
            end
        end
    end

    // EX / MEM
    always @(posedge clk) begin
        if (reset)
            mem_valid <= 1'b0;
        else if (env_event == 2'd0) begin
            mem_event <= exec_event;

            mem_valid        <= exec_valid;
            mem_address      <= add_result;
            mem_result       <= (jump || jump_reg) ? pc_plus4 : result;
            mem_store_data   <= rs2_data;
            mem_rd           <= rd;
            mem_funct3       <= funct3;
            mem_write_enable <= write_enable;
            mem_to_reg_r     <= mem_to_reg;
            mem_write_r      <= mem_write;
        end
    end

endmodule