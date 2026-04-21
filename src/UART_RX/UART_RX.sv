/*
MODULE: UART_RX.sv
DESCRIPTION: This module describes a UART Receiver. Different baudrates can be configured.
				 Has for inputs the serial data from a UART Tx and an asynchronous reset. 
				 For outputs the paralellized byte of Rx data, an Rx flag, and a parity error flag.
PARAMETERS:  Baudrate and parity can be configured according to the specified values:
			  * BAUDRATE: Number of bauds per second.
			  * PARITY: Type of parity bit or no parity check:
					- 0: No parity bit.
					- 1: Odd parity bit.
					- 2: Even parity bit.
AUTHOR: Kenneth Castillo
*/
module UART_RX 
#(
	parameter CLK_FREQ = 5000000,
	parameter BAUDRATE = 115200,
	parameter PARITY = 1
) (
	input 				 serialData,
	input 				 clk,
	input 				 rst,
	
	output logic [7:0] rxData,
	output logic 		 rxFlag,
	output logic 		 parityError
);

wire serialFF_ctrl_SIPO_w;
wire [7:0] SIPO_PIPO_w;
wire en_PIPO_w;
wire shift_SIPO_w;
wire errorD_parityOut_w;
wire loadError;

multiple_mode_register #(.DW(1), .MODE(1))
SerialFF
(
    .clk(clk),
    .rst(rst),
    .sync_rst(1'b0),
    .enb(1'b1),
    .l_s(1'b0),
    .inp(serialData),
    .out(serialFF_ctrl_SIPO_w)
);

ControlUnit #(.BAUD_N((CLK_FREQ+BAUDRATE/2)/BAUDRATE))
CTRLU
(
	.SD_FF(serialFF_ctrl_SIPO_w),
	.clk(clk),
	.rst(rst),
	.enable(en_PIPO_w),
	.shift(shift_SIPO_w),
	.complete(rxFlag),
	.loadError(loadError)
);

multiple_mode_register #(.DW(8), .MODE(3))
SIPO_reg
(
    .clk(clk),
    .rst(rst),
    .sync_rst(1'b0),
    .enb(shift_SIPO_w),
    .l_s(1'b0),
    .inp(serialFF_ctrl_SIPO_w),
    .out(SIPO_PIPO_w)
);

multiple_mode_register #(.DW(8), .MODE(0))
PIPO_reg
(
    .clk(clk),
    .rst(rst),
    .sync_rst(1'b0),
    .enb(en_PIPO_w),
    .l_s(1'b0),
    .inp(SIPO_PIPO_w),
    .out(rxData)
);

ErrorDetector #(.MODE(PARITY))
ERRORD
(
	.RxFrame(SIPO_PIPO_w),
	.parityBit(serialFF_ctrl_SIPO_w),
	.clk(clk),
	.rst(rst),
	.enable(loadError),
	.parityError(parityError)
);

endmodule
