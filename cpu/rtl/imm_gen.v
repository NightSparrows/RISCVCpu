// 將指令中的立即數解出來
// 就是 addi這種會直接把數值寫在指令裡的
module imm_gen (
    input wire [31:0] instruction,
    output reg [31:0] imm
);

    	wire [6:0] opcode = instruction[6:0];

	// I-Type 的 imm
	wire [31:0] imm_i =
		{{20{instruction[31]}}, instruction[31:20]};

	// S-Type 的 imm (它兩部分合起來)
	wire [31:0] imm_s =
		{{20{instruction[31]}}, instruction[31:25], instruction[11:7]};


	// B-Type 的 imm
	wire [31:0] imm_b = {
		{19{instruction[31]}},
		instruction[31],
		instruction[7],
		instruction[30:25],
		instruction[11:8],
		1'b0
	};

	// J-Type imm
	wire [31:0] imm_j = {
		{11{instruction[31]}},
		instruction[31],
		instruction[19:12],
		instruction[20],
		instruction[30:21],
		1'b0
	};

	// U-Type imm
	wire [31:0] imm_u = {
		instruction[31:12], 12'b0
	};

	always @(*) begin
		case (opcode)
			7'b0000011,
			7'b0010011,
			7'b1100111: imm = imm_i;

			7'b0100011: imm = imm_s;
			7'b1100011: imm = imm_b;
			7'b1101111: imm = imm_j;

			7'b0110111,
			7'b0010111: imm = imm_u;

			default: imm = 32'd0;
		endcase
	end

endmodule