`timescale 1ns / 1ps

module cpu_tb;

  reg clk = 0;
  reg reset = 1;

  wire [31:0] address;
  wire [31:0] instruction;

  wire [31:0] data_address;
  wire [31:0] data_read_data;

  wire [31:0] data_write_data;
  wire data_write_enable;

  wire [3:0] data_write_mask;

  wire [1:0] env_event;
  reg [63:0] cycle_count = 64'd0;

  wire data_request;
  wire data_ready;

  // cache <-> memory
  wire mem_request;
  wire mem_ready;

  wire [31:0] mem_address;
  wire [31:0] mem_read_data;
  wire [31:0] mem_write_data;

  wire mem_write_enable;
  wire [3:0] mem_write_mask;

  integer cache_hits;
  integer cache_misses;
  integer memory_stalls;
  integer writeback_count;

  cpu dut (
      .clk(clk),
      .reset(reset),
      .address(address),
      .instruction(instruction),
      .env_event(env_event),

      // memory
      .data_request(data_request),
      .data_ready(data_ready),
      .data_address(data_address),
      .data_read_data(data_read_data),
      .data_write_data(data_write_data),
      .data_write_enable(data_write_enable),
      .data_write_mask(data_write_mask)
  );

  data_cache u_cache (
      .clk  (clk),
      .reset(reset),

      // CPU side
      .cpu_request(data_request),
      .cpu_ready(data_ready),
      .cpu_address(data_address),
      .cpu_write_enable(data_write_enable),
      .cpu_write_data(data_write_data),
      .cpu_write_mask(data_write_mask),
      .cpu_read_data(data_read_data),

      // Memory side
      .mem_request(mem_request),
      .mem_ready(mem_ready),
      .mem_address(mem_address),
      .mem_write_enable(mem_write_enable),
      .mem_write_data(mem_write_data),
      .mem_write_mask(mem_write_mask),
      .mem_read_data(mem_read_data)
  );

  data_memory #(
      .LATENCY(5)
  ) u_dmem (
      .clk  (clk),
      .reset(reset),

      .request(mem_request),
      .ready  (mem_ready),

      .burst(1'b0),
      .last (),

      .address(mem_address),
      .write_enable(mem_write_enable),
      .write_data(mem_write_data),
      .write_mask(mem_write_mask),
      .read_data(mem_read_data)
  );

  instruction_memory u_imem (
      .address(address),
      .instruction(instruction)
  );

  // 每 5 ns 反轉一次 clk，完整週期是 10 ns。
  always #5 clk = ~clk;

  always @(posedge clk) begin
    if (reset) cycle_count <= 64'd0;
    else if (env_event == 2'd0) cycle_count <= cycle_count + 64'd1;
  end

  always @(posedge clk) begin
    if (!reset) begin
      if (dut.ex.valid) begin
        $display("FETCH_PC=%h EXEC_PC=%h INST=%h ADDR=%h DATA=%h WE=%b MTR=%b WB=%h", address,
                 dut.ex.pc, dut.ex.instruction, data_address, data_read_data, dut.ex.write_enable,
                 dut.ex.mem_to_reg, dut.write_back_data);
      end else begin
        $display("FETCH_PC=%h BUBBLE", address);
      end

      if (dut.stall && !dut.redirect) $display("STALL: ID_PC=%h", dut.id.pc);
    end
  end

  // 計算hit rate, stalls等
  always @(posedge clk) begin
    if (reset) begin
      cache_hits <= 0;
      cache_misses <= 0;
      memory_stalls <= 0;
      writeback_count <= 0;
    end else begin
      if (data_request && data_ready && !data_write_enable) begin
        if (u_cache.hit) cache_hits <= cache_hits + 1;
        else cache_misses <= cache_misses + 1;
      end

      if (dut.stall_mem) memory_stalls <= memory_stalls + 1;

      if (mem_request && mem_ready && mem_write_enable) writeback_count <= writeback_count + 1;
    end
  end

  initial begin
    u_dmem.memory[1] = 32'd123;

    $dumpfile("build/cpu.vcd");
    $dumpvars(0, cpu_tb);

    #10;
    reset = 0;

    wait (env_event != 2'd0);
    @(negedge clk);

    $display("Event  = %d", env_event);
    $display("Cycles = %d", cycle_count);

    $display("x1 = %d", dut.u_regs.registers[1]);
    $display("x2 = %d", dut.u_regs.registers[2]);
    $display("x3 = %d", dut.u_regs.registers[3]);
    $display("x4 = %d", dut.u_regs.registers[4]);
    $display("x5 = %d", dut.u_regs.registers[5]);
    $display("x6 = %d", dut.u_regs.registers[6]);
    $display("x7 = %d", dut.u_regs.registers[7]);
    $display("x8 = %d", dut.u_regs.registers[8]);
    $display("x9 = %d", dut.u_regs.registers[9]);
    $display("x10 = %d", dut.u_regs.registers[10]);
    $display("x11 = %d", dut.u_regs.registers[11]);
    $display("x12 = %d", dut.u_regs.registers[12]);
    $display("x13 = %d", dut.u_regs.registers[13]);
    $display("x14 = %d", dut.u_regs.registers[14]);
    $display("x15 = %d", dut.u_regs.registers[15]);
    $display("x16 = %d", dut.u_regs.registers[16]);
    $display("x17 = %h", dut.u_regs.registers[17]);
    $display("x18 = %h", dut.u_regs.registers[18]);
    $display("x19 = %d", dut.u_regs.registers[19]);
    $display("x20 = %d", dut.u_regs.registers[20]);
    $display("x21 = %d", dut.u_regs.registers[21]);
    $display("x22 = %d", dut.u_regs.registers[22]);
    $display("x23 = %d", dut.u_regs.registers[23]);
    $display("x24 = %d", dut.u_regs.registers[24]);
    $display("x25 = %d", dut.u_regs.registers[25]);
    $display("x26 = %d", dut.u_regs.registers[26]);
    $display("x27 = %h", dut.u_regs.registers[27]);
    $display("x28 = %h", dut.u_regs.registers[28]);
    $display("x29 = %h", dut.u_regs.registers[29]);
    $display("x30 = %h", dut.u_regs.registers[30]);
    $display("x31 = %h", dut.u_regs.registers[31]);
    $display("memory[3] = %h", u_dmem.memory[3]);
    $display("memory[2] = %d", u_dmem.memory[2]);
    $display("Return value = %d", dut.u_regs.registers[10]);
    $display("Cache hits    = %0d", cache_hits);
    $display("Cache misses  = %0d", cache_misses);
    $display("Memory stalls = %0d", memory_stalls);
    $display("Writebacks = %d", writeback_count);

    $finish;
  end

  initial begin
    #10000000;
    $display("Simulation timeout");
    $finish;
  end

endmodule
