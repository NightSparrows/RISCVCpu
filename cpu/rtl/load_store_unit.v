// Load Store Unit (LSU)
// CPU與Memory之間的資料格式處裡
module load_store_unit (
	input wire [31:0] address,
	input wire [2:0] funct3,
	input wire [31:0] store_data,
	input wire [31:0] read_data,

	output wire [31:0] write_data,
	output wire [3:0] write_mask,
	output reg [31:0] load_data
);

	wire [4:0] byte_shift = {address[1:0], 3'b000};
	wire [31:0] load_shifted = read_data >> byte_shift;

	assign write_data = store_data << byte_shift;

	assign write_mask =
		(funct3 == 3'b000) ? (4'b0001 << address[1:0]) :	// write byte
		(funct3 == 3'b001) ? (4'b0011 << address[1:0]) :	// write short
		(funct3 == 3'b010) ? 4'b1111 : 4'b0000;			// write word

	always @(*) begin
		case (funct3)
			3'b000: load_data = {{24{load_shifted[7]}}, load_shifted[7:0]};
			3'b001: load_data = {{16{load_shifted[15]}}, load_shifted[15:0]};
			3'b010: load_data = read_data;
			3'b100: load_data = {24'b0, load_shifted[7:0]};
			3'b101: load_data = {16'b0, load_shifted[15:0]};
			default: load_data = 32'd0;
		endcase
	end

endmodule
