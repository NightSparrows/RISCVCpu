module register_file (
    input wire clk,

    input wire [4:0] rs1,
    input wire [4:0] rs2,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data,

    input wire [4:0] rd,
    input wire [31:0] write_data,
    input wire write_enable
);

    reg [31:0] registers [0:31];

    assign rs1_data = rs1 == 5'd0 ? 32'd0 : registers[rs1];
    assign rs2_data = rs2 == 5'd0 ? 32'd0 : registers[rs2];

    always @(posedge clk) begin
        if (write_enable && rd != 5'd0)
            registers[rd] <= write_data;
    end

endmodule