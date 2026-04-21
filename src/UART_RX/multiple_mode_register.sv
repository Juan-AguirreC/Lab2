/*
MODULE: multiple_mode_register.sv
DESCRIPTION: Parametrized module capable of synthetizing multiple
				 different operation type and data width registers.
MODE selection:
				* 	0: PIPO - Parallel In Parallel Out. (Always loads 'inp').
				* 	1: SISO - Serial In Serial Out. Serial In: inp[0].
				* 	2: PISO - Parallel In Serial Out (LSB first). 
				* 		If load=1: Loads 'inp'. 
				* 		If load=0: Shifts Right (inserts 0s at MSB).
				* 	3: SIPO - Serial In Parallel Out (LSB first). Shifts Right. Serial In: inp[0].
AUTHOR: Kenneth Castillo
*/

module multiple_mode_register #(
	parameter DW = 4, 
	parameter MODE = 0
) (
	input  bit            clk,
	input  bit            rst,			// Async Reset (Active Low)
	input  bit            sync_rst, 	// Sync Reset (Active High)
	input  logic          enb,      	// Enable the register
	input  logic          l_s,     	// Control signal: 1=Load Parallel, 0=Shift (Used in PISO)
	input  logic [DW-1:0] inp,      	// Data Input (Parallel or Serial bits)
	output logic [DW-1:0] out       	// Data Output
);

logic [DW-1:0] rgstr_r;
logic [DW-1:0] next_rgstr;

// Flip-Flop Generation (Sequential Logic)
always_ff @(posedge clk or negedge rst) begin : rgstr_label
	if (!rst)
		rgstr_r <= '0;
	else if (sync_rst)
		rgstr_r <= '0;
	else if (enb)
		rgstr_r <= next_rgstr;
end : rgstr_label

// Next State Logic (Combinational)
always_comb begin : mode_selector
	next_rgstr = rgstr_r; // Default to hold state

	case (MODE)
		// PIPO: Always loads parallel input
		0: next_rgstr = inp;

		// SISO: Serial in from inp[0]
		1: next_rgstr = inp;

		// PISO: Load or Shift (LSB first)
		2: begin
			if (l_s)
				next_rgstr = inp; // Parallel Load
			else
				next_rgstr = {1'b0, rgstr_r[DW-1:1]}; // Shift Right (Insert 0s)
		end

		// SIPO: Shift Right (LSB first). Serial in from inp[DW-1]
		3: next_rgstr = {inp[0], rgstr_r[DW-1:1]};

		default: next_rgstr = rgstr_r;
	endcase
end

assign out = rgstr_r;

endmodule
