module data_memory (
    input wire clk,
    input wire write_enable,
    input wire [3:0] write_mask,

    input wire [31:0] address,
    input wire [31:0] write_data,
    output wire [31:0] read_data
);

    reg [31:0] memory [0:255];

    assign read_data = memory[address[9:2]];

    always @(posedge clk) begin
        if (write_enable) begin
            if (write_mask[0])
                memory[address[9:2]][7:0] <= write_data[7:0];

            if (write_mask[1])
                memory[address[9:2]][15:8] <= write_data[15:8];

            if (write_mask[2])
                memory[address[9:2]][23:16] <= write_data[23:16];

            if (write_mask[3])
                memory[address[9:2]][31:24] <= write_data[31:24];
        end
    end

endmodule