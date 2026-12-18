
module alu (
	input wire [31:0] a,
	input wire [31:0] b,
	input wire [3:0] op,
	output reg [31:0] result,
	output wire [31:0] add_result
);
	assign add_result = a + b;

	always @(*) begin
		case (op)
			4'b0000 : result = a + b;			// ADD
			4'b1000 : result = a - b;			// SUB
			4'b0001 : result = a << b[4:0];			// SLL, SLLI 左移		//
			4'b0010 : result = ($signed(a) < $signed(b));	// SLT, SLTI signed 比較
			4'b0011 : result = (a < b);			// SLTU, SLTIU unsigned 比較
			4'b0100 : result = a ^ b;			// XOR
			4'b0101 : result = a >> b[4:0];			// SRL 邏輯右移
			4'b1101 : result = $signed(a) >>> b[4:0];	// SRA 算數右移
			4'b0110 : result = a | b;			// OR
			4'b0111 : result = a & b;			// AND
			default: result = 32'd0;
		endcase
	end

endmodule
