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
    logic dirty;
    logic [26:0] tag;
    logic [31:0] data;
  } cache_line_t;

  typedef enum logic [1:0] {
    LOOKUP,
    // 正在寫入記憶體，等他寫完
    WRITE_BACK,
    // 正在向 Memory 請求新資料，等待回應
    REFILL
  } state_t;

  state_t state;

  cache_line_t way0[0:7];
  cache_line_t way1[0:7];

  cache_line_t line0, line1;
  cache_line_t victim;

  logic [7:0] lru;
  logic victim_way;

  wire [2:0] index = cpu_address[4:2];
  wire [26:0] tag = cpu_address[31:5];

  assign line0 = way0[index];
  assign line1 = way1[index];

  // Hit detection
  wire hit0 = line0.valid && (line0.tag == tag);
  wire hit1 = line1.valid && (line1.tag == tag);
  wire hit = hit0 || hit1;

  // Replacement selection
  wire replace_way = !line0.valid ? 1'b0 : !line1.valid ? 1'b1 : lru[index];

  wire replace_dirty = replace_way ? (line1.valid && line1.dirty) : (line0.valid && line0.dirty);

  assign victim = victim_way ? line1 : line0;

  // Merge store data
  wire [31:0] byte_mask = {
    {8{cpu_write_mask[3]}}, {8{cpu_write_mask[2]}}, {8{cpu_write_mask[1]}}, {8{cpu_write_mask[0]}}
  };

  wire [31:0] hit_data = hit0 ? line0.data : line1.data;

  wire [31:0] store_base = (state == REFILL) ? mem_read_data : hit_data;

  wire [31:0] merged_data = (store_base & ~byte_mask) | (cpu_write_data & byte_mask);

  // CPU response
  assign cpu_ready        = cpu_request && !reset && 
  ((state == LOOKUP && hit) || (state == REFILL && mem_ready));

  assign cpu_read_data = (state == REFILL) ? mem_read_data : hit_data;

  // Memory interface
  assign mem_request = cpu_request && !reset && (state != LOOKUP);

  assign mem_address =
    (state == WRITE_BACK)
        ? {victim.tag, index, 2'b00}
        : {cpu_address[31:2], 2'b00};

  assign mem_write_enable = (state == WRITE_BACK);
  assign mem_write_data = victim.data;
  assign mem_write_mask = 4'b1111;

  // Cache controller
  always_ff @(posedge clk) begin
    if (reset) begin
      state <= LOOKUP;
      lru <= '0;
      victim_way <= 1'b0;

      for (integer i = 0; i < 8; i = i + 1) begin
        way0[i] <= '0;
        way1[i] <= '0;
      end

    end else begin
      case (state)
        LOOKUP: begin
          if (cpu_request) begin
            if (hit) begin
              lru[index] <= hit0 ? 1'b1 : 1'b0;

              if (cpu_write_enable) begin
                if (hit0) way0[index] <= {1'b1, 1'b1, tag, merged_data};
                else way1[index] <= {1'b1, 1'b1, tag, merged_data};
              end
            end else begin
              victim_way <= replace_way;

              if (replace_dirty) state <= WRITE_BACK;
              else state <= REFILL;
            end
          end
        end
        WRITE_BACK: begin
          if (mem_ready) state <= REFILL;
        end

        REFILL: begin
          if (mem_ready) begin
            if (victim_way == 1'b0)
              way0[index] <= {
                1'b1, cpu_write_enable, tag, cpu_write_enable ? merged_data : mem_read_data
              };
            else
              way1[index] <= {
                1'b1, cpu_write_enable, tag, cpu_write_enable ? merged_data : mem_read_data
              };

            lru[index] <= ~victim_way;
            state <= LOOKUP;
          end
        end

        default: state <= LOOKUP;
      endcase
    end
  end

endmodule
