module cpu (
    input wire clk,
    input wire reset,

    output wire [31:0] address,
    input  wire [31:0] instruction,

    output wire [1:0] env_event,

    // memory
    // 記憶體完成訊號
    input  wire data_ready,
    // request 記憶體資料
    output wire data_request,

    output wire [31:0] data_address,

    input  wire [31:0] data_read_data,
    output wire [31:0] data_write_data,
    output wire        data_write_enable,
    output wire [ 3:0] data_write_mask
);

  // ==================================================
  // Pipeline Registers
  // ==================================================

  typedef struct packed {
    logic valid;
    logic [31:0] predicted_next_pc;
    logic [31:0] pc;
    logic [31:0] instruction;
  } if_id_t;

  typedef struct packed {
    logic valid;
    logic [31:0] predicted_next_pc;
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

  typedef struct packed {
    logic valid;

    logic [31:0] address;
    logic [31:0] result;
    logic [31:0] store_data;

    logic [4:0] rd;
    logic [2:0] funct3;

    logic reg_write;
    logic load;
    logic store;

    logic [1:0] event_code;
  } ex_mem_t;

  if_id_t id;
  id_ex_t ex;
  ex_mem_t mem;

  // ==================================================
  // Signals
  // ==================================================

  // Pipeline
  wire hold_pc;
  wire flush_id, flush_ex, flush_mem;
  wire advance_front, advance_mem;

  // IF
  wire [31:0] next_address;

  wire [31:0] predicted_next_pc;
  wire [31:0] actual_next_pc;

  // ID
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

  // EX
  wire [31:0] alu_a, alu_b;
  wire [31:0] result, add_result;
  wire [31:0] pc_plus4;
  wire [31:0] ex_forward_data;

  wire equal, less;
  wire branch_condition;
  wire branch_taken;
  wire redirect;

  wire [1:0] exec_event;

  // MEM / WB
  wire [31:0] load_data;
  wire [31:0] write_back_data;

  // Hazard
  wire ex_hit_rs1, ex_hit_rs2;
  wire mem_hit_rs1, mem_hit_rs2;
  wire stall;
  wire stall_mem;


  // ==================================================
  // Pipeline Control
  // ==================================================

  pipeline_control u_pipeline_control (
      .reset(reset),
      .stall_id(stall),
      .stall_mem(stall_mem),
      .redirect(redirect),
      .exec_stop(exec_event != 2'd0),
      .halted(env_event != 2'd0),

      .hold_pc(hold_pc),

      .flush_id (flush_id),
      .flush_ex (flush_ex),
      .flush_mem(flush_mem),

      .advance_front(advance_front),
      .advance_mem  (advance_mem)
  );

  // ==================================================
  // Instruction Fetch (IF)
  // ==================================================

  pc u_pc (
      .clk(clk),
      .reset(reset),
      .next_address(next_address),
      .address(address)
  );

  branch_predictor u_predictor (
      .pc(address),
      .instruction(instruction),
      .predicted_next_pc(predicted_next_pc)
  );

  assign next_address = hold_pc ? address : redirect ? actual_next_pc : predicted_next_pc;

  // ==================================================
  // Instruction Decode (ID)
  // ==================================================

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

      .rd(mem.rd),
      .write_enable(mem.valid && mem.reg_write && advance_mem),
      .write_data(write_back_data)
  );

  imm_gen u_imm (
      .instruction(id.instruction),
      .imm(id_imm)
  );

  // ==================================================
  // Execute (EX)
  // ==================================================

  assign alu_a = (ex.alu_src_a == 2'd1) ? 32'd0 : (ex.alu_src_a == 2'd2) ? ex.pc : ex.rs1_data;

  assign alu_b = ex.alu_src ? ex.imm : ex.rs2_data;

  alu u_alu (
      .a(alu_a),
      .b(alu_b),
      .op(ex.alu_op),
      .result(result),
      .add_result(add_result)
  );

  assign pc_plus4 = ex.pc + 32'd4;

  // Branch

  assign equal = ex.rs1_data == ex.rs2_data;

  assign less = ex.funct3[1] ? (ex.rs1_data < ex.rs2_data) : ($signed(
      ex.rs1_data
  ) < $signed(
      ex.rs2_data
  ));

  assign branch_condition = ex.funct3[2] ? less : equal;

  assign branch_taken = ex.jump || (ex.branch && (branch_condition ^ ex.funct3[0]));

  assign actual_next_pc = 
          ex.jump_reg ? (result & 32'hfffffffe) :
          branch_taken ? ex.pc + ex.imm :
            ex.pc + 32'd4;

  assign redirect = ex.valid && (actual_next_pc != ex.predicted_next_pc);

  // Forwarding result

  assign ex_forward_data = (ex.jump || ex.jump_reg) ? pc_plus4 : result;

  // Environment events

  assign exec_event =
        (reset || !ex.valid) ? 2'd0 :
        (ex.instruction == 32'h00000073) ? 2'd1 :
        (ex.instruction == 32'h00100073) ? 2'd2 :
                                         2'd0;

  // ==================================================
  // Memory Access / Write Back (MEM / WB)
  // ==================================================

  load_store_unit u_lsu (
      .address(mem.address),
      .funct3(mem.funct3),
      .store_data(mem.store_data),
      .read_data(data_read_data),

      .write_data(data_write_data),
      .write_mask(data_write_mask),
      .load_data (load_data)
  );

  assign data_address = mem.address;

  assign data_write_enable = mem.valid && mem.store && !reset;

  assign write_back_data = mem.load ? load_data : mem.result;

  assign env_event = (reset || !mem.valid) ? 2'd0 : mem.event_code;

  assign data_request = !reset && mem.valid && (mem.load || mem.store);

  // Memory stall 資料還沒準備好
  assign stall_mem = data_request && !data_ready;

  // ==================================================
  // Hazard Detection
  // ==================================================

  hazard_unit u_hazard (
      .id_valid(id.valid),
      .id_opcode(id_opcode),
      .id_rs1(id_rs1),
      .id_rs2(id_rs2),

      .ex_valid(ex.valid),
      .ex_write_enable(ex.write_enable),
      .ex_load(ex.mem_to_reg),
      .ex_rd(ex.rd),

      .mem_valid(mem.valid),
      .mem_write_enable(mem.reg_write),
      .mem_rd(mem.rd),

      .ex_hit_rs1(ex_hit_rs1),
      .ex_hit_rs2(ex_hit_rs2),
      .mem_hit_rs1(mem_hit_rs1),
      .mem_hit_rs2(mem_hit_rs2),
      .stall_id(stall)
  );

  // ==================================================
  // IF -> ID
  // ==================================================

  always_ff @(posedge clk) begin
    if (flush_id) begin
      id.valid <= 1'b0;

    end else if (advance_front) begin
      id.valid             <= 1'b1;
      id.predicted_next_pc <= predicted_next_pc;
      id.pc                <= address;
      id.instruction       <= instruction;
    end
  end

  // ==================================================
  // ID -> EX
  // ==================================================

  always_ff @(posedge clk) begin
    if (flush_ex) begin
      ex.valid <= 1'b0;

    end else if (advance_front) begin
      if (stall) begin
        ex.valid <= 1'b0;

      end else begin
        ex.valid <= id.valid;
        ex.predicted_next_pc <= id.predicted_next_pc;
        ex.pc <= id.pc;
        ex.instruction <= id.instruction;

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

  // ==================================================
  // EX -> MEM
  // ==================================================

  always_ff @(posedge clk) begin
    if (flush_mem) begin
      mem.valid <= 1'b0;

    end else if (advance_mem) begin
      mem.valid      <= ex.valid;

      mem.address    <= add_result;
      mem.result     <= ex_forward_data;
      mem.store_data <= ex.rs2_data;

      mem.rd         <= ex.rd;
      mem.funct3     <= ex.funct3;

      mem.reg_write  <= ex.write_enable;
      mem.load       <= ex.mem_to_reg;
      mem.store      <= ex.mem_write;

      mem.event_code <= exec_event;
    end
  end

endmodule
