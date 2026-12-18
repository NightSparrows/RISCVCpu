module data_memory #(
    parameter integer LATENCY = 5
) (
    input wire clk,
    input wire reset,

    input  wire request,
    output wire ready,

    input wire write_enable,
    input wire [31:0] address,
    input wire [31:0] write_data,
    input wire [3:0] write_mask,

    output wire [31:0] read_data
);

  reg [31:0] memory[0:255];

  localparam COUNT_WIDTH = (LATENCY > 1) ? $clog2(LATENCY) : 1;

  reg [COUNT_WIDTH-1:0] counter;

  wire [7:0] index = address[9:2];

  assign ready = request && (counter == LATENCY - 1);

  assign read_data = ready ? memory[index] : 32'bx;

  always @(posedge clk) begin
    if (reset || !request) begin
      counter <= 0;

    end else if (ready) begin
      counter <= 0;

      if (write_enable) begin
        if (write_mask[0]) memory[index][7:0] <= write_data[7:0];

        if (write_mask[1]) memory[index][15:8] <= write_data[15:8];

        if (write_mask[2]) memory[index][23:16] <= write_data[23:16];

        if (write_mask[3]) memory[index][31:24] <= write_data[31:24];
      end

    end else begin
      counter <= counter + 1'b1;
    end
  end

endmodule
