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
    logic [26:0] tag;
    logic [31:0] data;
  } cache_line_t;

  cache_line_t way0[0:7];
  cache_line_t way1[0:7];

  cache_line_t line0, line1;

  logic [ 7:0] lru;

  wire  [ 2:0] index = cpu_address[4:2];
  wire  [26:0] tag = cpu_address[31:5];

  assign line0 = way0[index];
  assign line1 = way1[index];

  // Hit detection
  wire hit0 = line0.valid && (line0.tag == tag);
  wire hit1 = line1.valid && (line1.tag == tag);

  wire hit = hit0 || hit1;
  wire read_hit = !cpu_write_enable && hit;

  // Replace selection
  wire replace_way = !line0.valid ? 1'b0 : !line1.valid ? 1'b1 : lru[index];

  // CPU response
  assign cpu_ready        = cpu_request && (read_hit || mem_ready);

  assign cpu_read_data    = read_hit ? (hit0 ? line0.data : line1.data) : mem_read_data;

  // Memory interface
  assign mem_request      = cpu_request && !read_hit;
  assign mem_address      = cpu_address;
  assign mem_write_enable = cpu_write_enable;
  assign mem_write_data   = cpu_write_data;
  assign mem_write_mask   = cpu_write_mask;

  // Cache state
  always_ff @(posedge clk) begin
    if (reset) begin
      lru <= 8'd0;

      for (integer i = 0; i < 8; i = i + 1) begin
        way0[i] <= '0;
        way1[i] <= '0;
      end

    end else if (cpu_request && read_hit) begin
      lru[index] <= hit0 ? 1'b1 : 1'b0;

    end else if (mem_request && mem_ready) begin
      if (cpu_write_enable) begin
        if (hit0) way0[index] <= '0;
        if (hit1) way1[index] <= '0;
      end else if (replace_way == 1'b0) begin
        way0[index] <= {1'b1, tag, mem_read_data};
        lru[index]  <= 1'b1;

      end else begin
        way1[index] <= {1'b1, tag, mem_read_data};
        lru[index]  <= 1'b0;
      end
    end
  end

endmodule
