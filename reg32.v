module register32 (
    input wire clk,
    input wire reset,
    input wire enable,
    input wire [31:0] d,
    output reg [31:0] q
);

    always @(posedge clk) begin
	if (reset)
		q <= 32'd0;
	else if (enable)
		q <= d;
    end

endmodule