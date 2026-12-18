// 檢測Hazard的
module hazard_unit (
    input wire id_valid,
    input wire [6:0] id_opcode,
    input wire [4:0] id_rs1,
    id_rs2,

    input wire ex_valid,
    input wire ex_write_enable,
    input wire ex_load,
    input wire [4:0] ex_rd,

    input wire mem_valid,
    input wire mem_write_enable,
    input wire [4:0] mem_rd,

    output wire ex_hit_rs1,
    ex_hit_rs2,
    output wire mem_hit_rs1,
    mem_hit_rs2,
    output wire stall_id
);

  wire uses_rs2 = id_opcode == 7'b0110011 || id_opcode == 7'b0100011 || id_opcode == 7'b1100011;

  wire uses_rs1 =
		uses_rs2 ||
		id_opcode == 7'b0010011 ||
		id_opcode == 7'b0000011 ||
		id_opcode == 7'b1100111;

  // 是否有目的暫存器(rd: Destination register)
  wire ex_produces_rd = ex_valid && ex_write_enable && ex_rd != 0;
  wire mem_produces_rd = mem_valid && mem_write_enable && mem_rd != 0;

  assign ex_hit_rs1 = ex_produces_rd && uses_rs1 && id_rs1 == ex_rd;
  assign ex_hit_rs2 = ex_produces_rd && uses_rs2 && id_rs2 == ex_rd;

  assign mem_hit_rs1 = mem_produces_rd && uses_rs1 && id_rs1 == mem_rd;
  assign mem_hit_rs2 = mem_produces_rd && uses_rs2 && id_rs2 == mem_rd;

  assign stall_id = id_valid && ex_load && (ex_hit_rs1 || ex_hit_rs2);






endmodule
