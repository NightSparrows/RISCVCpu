
module alu (
	input wire [31:0] a,
	input wire [31:0] b,
	input wire op,
	output wire [31:0] result
);

	assign result = op ? (a - b) : (a + b);

endmodule
