module data_cache (
    input wire clk,
    input wire reset,

    // CPU interface
    input  wire cpu_request,
    output wire cpu_ready,

    input wire [31:0] cpu_address,
    input wire cpu_write_enable,
    input wire [31:0] cpu_write_data,
    input wire [3:0] cpu_write_mask,
    output wire [31:0] cpu_read_data,

    // Memory interface
    output wire mem_request,
    input  wire mem_ready,

    output wire [31:0] mem_address,
    output wire mem_write_enable,
    output wire [31:0] mem_write_data,
    output wire [3:0] mem_write_mask,
    input wire [31:0] mem_read_data
);

  typedef struct packed {
    logic valid;
    logic [25:0] tag;
    logic [31:0] data;
  } cache_line_t;

  cache_line_t lines[0:15];
  cache_line_t line;

  wire [3:0] index = cpu_address[5:2];
  wire [25:0] tag = cpu_address[31:6];

  assign line = lines[index];

  wire hit = line.valid && (line.tag == tag);

  wire read_hit = !cpu_write_enable && hit;

  // CPU response
  assign cpu_ready        = cpu_request && (read_hit || mem_ready);

  assign cpu_read_data    = read_hit ? line.data : mem_read_data;

  // Memory request
  assign mem_request      = cpu_request && !read_hit;

  assign mem_address      = cpu_address;
  assign mem_write_enable = cpu_write_enable;
  assign mem_write_data   = cpu_write_data;
  assign mem_write_mask   = cpu_write_mask;

  // Cache state
  always_ff @(posedge clk) begin
    if (reset) begin
      for (integer i = 0; i < 16; i = i + 1) lines[i] <= '0;

    end else if (mem_request && mem_ready) begin
      if (cpu_write_enable) begin
        if (hit) lines[index] <= '0;
      end else begin
        lines[index] <= {1'b1, tag, mem_read_data};
      end
    end
  end

endmodule
