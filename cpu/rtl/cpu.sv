module cpu (
    input wire clk,
    input wire reset,

    output wire [31:0] address,
    input  wire [31:0] instruction,

    output wire [31:0] data_address,
    input wire [31:0] data_read_data,
    output wire [31:0] data_write_data,
    output wire data_write_enable,
    output wire [3:0] data_write_mask,

    output wire [1:0] env_event
);

  // ==================== Pipeline Types ====================

  typedef struct packed {
    logic [31:0] pc;
    logic [31:0] instruction;
    logic valid;
  } if_id_t;

  typedef struct packed {
    logic valid;
    logic [31:0] pc;
    logic [31:0] instruction;

    logic [4:0] rd;
    logic [2:0] funct3;

    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    logic [31:0] imm;

    logic [3:0] alu_op;
    logic [1:0] alu_src_a;
    logic alu_src;

    logic write_enable;
    logic mem_to_reg;
    logic mem_write;

    logic branch;
    logic jump;
    logic jump_reg;
  } id_ex_t;

  if_id_t id;
  id_ex_t ex;

  // ==================== IF ====================

  wire [31:0] next_address;

  // ==================== ID ====================

  wire [4:0] id_rs1, id_rs2, id_rd;
  wire [6:0] id_opcode, id_funct7;
  wire [2:0] id_funct3;

  wire [31:0] id_rs1_data, id_rs2_data;
  wire [31:0] id_imm;

  wire [3:0] id_alu_op;
  wire [1:0] id_alu_src_a;
  wire id_alu_src;

  wire id_write_enable;
  wire id_mem_to_reg, id_mem_write;
  wire id_branch, id_jump, id_jump_reg;

  // ==================== EX ====================

  wire [31:0] alu_a, alu_b;
  wire [31:0] result;
  wire [31:0] add_result;
  wire [31:0] pc_plus4;

  wire equal;
  wire less;
  wire branch_condition;
  wire branch_taken;
  wire redirect;

  wire [1:0] exec_event;
  wire [31:0] ex_forward_data;

  // ==================== MEM / WB ====================

  reg mem_valid;

  reg [31:0] mem_address;
  reg [31:0] mem_result;
  reg [31:0] mem_store_data;

  reg [4:0] mem_rd;
  reg [2:0] mem_funct3;

  reg mem_write_enable;
  reg mem_to_reg_r;
  reg mem_write_r;

  reg [1:0] mem_event;

  wire [31:0] load_data;
  wire [31:0] write_back_data;

  // ==================== Hazard ====================

  wire ex_hit_rs1, ex_hit_rs2;
  wire mem_hit_rs1, mem_hit_rs2;
  wire stall;

  // ==================== IF Modules ====================

  pc u_pc (
      .clk(clk),
      .reset(reset),
      .next_address(next_address),
      .address(address)
  );

  // ==================== ID Modules ====================

  decoder u_decoder (
      .instruction(id.instruction),

      .rs1(id_rs1),
      .rs2(id_rs2),
      .rd(id_rd),
      .opcode(id_opcode),
      .funct3(id_funct3),
      .funct7(id_funct7)
  );

  control u_control (
      .opcode(id_opcode),
      .funct3(id_funct3),
      .funct7(id_funct7),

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
      .clk(clk),

      .rs1(id_rs1),
      .rs2(id_rs2),
      .rs1_data(id_rs1_data),
      .rs2_data(id_rs2_data),

      .rd(mem_rd),
      .write_enable(mem_valid && mem_write_enable && !reset),
      .write_data(write_back_data)
  );

  imm_gen u_imm (
      .instruction(id.instruction),
      .imm(id_imm)
  );

  // ==================== EX Modules ====================

  alu u_alu (
      .a(alu_a),
      .b(alu_b),
      .op(ex.alu_op),
      .result(result),
      .add_result(add_result)
  );

  // ==================== MEM Modules ====================

  load_store_unit u_lsu (
      .address(mem_address),
      .funct3(mem_funct3),
      .store_data(mem_store_data),
      .read_data(data_read_data),

      .write_data(data_write_data),
      .write_mask(data_write_mask),
      .load_data (load_data)
  );

  // ==================== Hazard Unit ====================

  hazard_unit u_hazard (
      .id_valid(id.valid),
      .id_opcode(id_opcode),
      .id_rs1(id_rs1),
      .id_rs2(id_rs2),

      .ex_valid(ex.valid),
      .ex_write_enable(ex.write_enable),
      .ex_load(ex.mem_to_reg),
      .ex_rd(ex.rd),

      .mem_valid(mem_valid),
      .mem_write_enable(mem_write_enable),
      .mem_rd(mem_rd),

      .ex_hit_rs1(ex_hit_rs1),
      .ex_hit_rs2(ex_hit_rs2),
      .mem_hit_rs1(mem_hit_rs1),
      .mem_hit_rs2(mem_hit_rs2),
      .stall_id(stall)
  );

  // ==================== EX Logic ====================

  assign alu_a = (ex.alu_src_a == 2'd1) ? 32'd0 : (ex.alu_src_a == 2'd2) ? ex.pc : ex.rs1_data;

  assign alu_b = ex.alu_src ? ex.imm : ex.rs2_data;

  assign pc_plus4 = ex.pc + 32'd4;

  assign equal = ex.rs1_data == ex.rs2_data;

  assign less = ex.funct3[1] ? (ex.rs1_data < ex.rs2_data) : ($signed(
      ex.rs1_data
  ) < $signed(
      ex.rs2_data
  ));

  assign branch_condition = ex.funct3[2] ? less : equal;

  assign branch_taken = ex.jump || (ex.branch && (branch_condition ^ ex.funct3[0]));

  assign redirect = ex.valid && (ex.jump_reg || branch_taken);

  assign ex_forward_data = (ex.jump || ex.jump_reg) ? pc_plus4 : result;

  // ==================== Events ====================

  assign exec_event =
        (reset || !ex.valid) ? 2'd0 :
        (ex.instruction == 32'h00000073) ? 2'd1 :
        (ex.instruction == 32'h00100073) ? 2'd2 :
                                         2'd0;

  assign env_event = (reset || !mem_valid) ? 2'd0 : mem_event;

  // ==================== Next PC ====================

  assign next_address =
        (env_event != 2'd0 || exec_event != 2'd0) ? address :
        redirect ? (ex.jump_reg
                     ? (result & 32'hfffffffe)
                     : (ex.pc + ex.imm)) :
        stall ? address :
        address + 32'd4;

  // ==================== MEM / WB Logic ====================

  assign data_address = mem_address;

  assign data_write_enable = mem_valid && mem_write_r && !reset;

  assign write_back_data = mem_to_reg_r ? load_data : mem_result;

  // ==================== IF/ID & ID/EX Registers ====================

  always_ff @(posedge clk) begin
    if (reset || redirect || exec_event != 2'd0) begin
      id.valid <= 1'b0;
      ex.valid <= 1'b0;

    end else if (env_event == 2'd0) begin
      if (stall) begin
        ex.valid <= 1'b0;

      end else begin
        // IF -> ID
        id.pc <= address;
        id.instruction <= instruction;
        id.valid <= 1'b1;

        // ID -> EX
        ex.pc <= id.pc;
        ex.instruction <= id.instruction;
        ex.valid <= id.valid;

        ex.rd <= id_rd;
        ex.funct3 <= id_funct3;

        ex.rs1_data <= ex_hit_rs1 ? ex_forward_data : mem_hit_rs1 ? write_back_data : id_rs1_data;

        ex.rs2_data <= ex_hit_rs2 ? ex_forward_data : mem_hit_rs2 ? write_back_data : id_rs2_data;

        ex.imm <= id_imm;

        ex.alu_op <= id_alu_op;
        ex.alu_src_a <= id_alu_src_a;
        ex.alu_src <= id_alu_src;

        ex.write_enable <= id_write_enable;
        ex.mem_to_reg <= id_mem_to_reg;
        ex.mem_write <= id_mem_write;

        ex.branch <= id_branch;
        ex.jump <= id_jump;
        ex.jump_reg <= id_jump_reg;
      end
    end
  end

  // ==================== EX/MEM Register ====================

  always_ff @(posedge clk) begin
    if (reset) begin
      mem_valid <= 1'b0;

    end else if (env_event == 2'd0) begin
      mem_event        <= exec_event;

      mem_valid        <= ex.valid;
      mem_address      <= add_result;
      mem_result       <= ex_forward_data;
      mem_store_data   <= ex.rs2_data;

      mem_rd           <= ex.rd;
      mem_funct3       <= ex.funct3;

      mem_write_enable <= ex.write_enable;
      mem_to_reg_r     <= ex.mem_to_reg;
      mem_write_r      <= ex.mem_write;
    end
  end

endmodule
