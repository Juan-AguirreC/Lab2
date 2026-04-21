/*
MODULE: ErrorDetector.sv
DESCRIPTION: This module checks wether there are errors in the received UART frame.
				 If the parameter configures even or odd parity, this module evaluates if
				 the received byte of data is coherent with the 9th original parity bit.
MODE selection:
				* 	0: NONE - Parity bit is always set to [0]. No parity check.
				* 	1: ODD  - Parity bit set to [1] if the number of data bits set is even.
				* 	2: EVEN - Parity bit set to [1] if the number of data bits set is odd.
AUTHOR: Kenneth Castillo
*/
module ErrorDetector
#(
	parameter MODE = 0
)
(
	input  [7:0] RxFrame,
	input 		 parityBit,
	input 		 clk,
	input 		 rst,
	input 		 enable,
	output logic parityError
);

logic parityCalc, errorD_parityOut_w;

always_comb begin
	parityCalc = ^RxFrame;

	case (MODE)
		0: errorD_parityOut_w = 1'b0;
		1: errorD_parityOut_w = ~(parityBit ^ parityCalc);
		2: errorD_parityOut_w = parityBit ^ parityCalc;
	endcase
end

multiple_mode_register #(.DW(1), .MODE(1))
ErrorReg
(
    .clk(clk),
    .rst(rst),
    .sync_rst(1'b0),
    .enb(enable),
    .l_s(1'b0),
    .inp(errorD_parityOut_w),
    .out(parityError)
);

endmodule
