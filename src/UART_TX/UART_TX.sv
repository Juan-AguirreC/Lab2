/*
Descripcion:
Transmisor UART. Integra los bloques necesarios para enviar un byte
de forma serial: control FSM, generador de baud, contador de bits,
generador de paridad y registro PISO para el desplazamiento.
*/

/// Autor: Miguel Aguirre

module UART_TX
#(
	parameter CLK_FREQ = 5000000,
	parameter BAUDRATE = 115200,
	parameter ODD = 1,
	parameter EVEN = 0
)
(

	input logic [7:0] data_in, // dato a transmitir
	input logic rst, clk, start,
	output logic tx,           // linea serial de salida
	output logic ready         // indica que el transmisor esta listo
	
);

	// señales internas
	logic load_piso, enable_Baud, shift_piso;
	logic st, baud_flag, start_bit, stop_bit, parity_bit, tx_wr;
	logic [4:0] N_bit;
	logic [11:0] data;

	/////////////////////////////////////////////////
	// deteccion de flanco del start
	/////////////////////////////////////////////////

	detector dec(
		.clk(clk),
		.Botton(start),
		.start(st)
	);

	/////////////////////////////////////////////////
	// FSM de control
	/////////////////////////////////////////////////

	UART_TX_Control con(
		.clk(clk),
		.rst(rst),
		.start(st),
		.N_bit(N_bit),
		.load_piso(load_piso),
		.enable_Baud(enable_Baud),
		.shift_piso(shift_piso),
		.ready(ready)
	);

	/////////////////////////////////////////////////
	// generador de baud
	/////////////////////////////////////////////////

	Baud_Generator #(
		.BAUD_CYCLES((CLK_FREQ+BAUDRATE/2)/BAUDRATE)
	) baud
	(
		.enable_Baud(enable_Baud),
		.clk(clk),
		.rst(rst),
		.baud_flag(baud_flag)
	);

	/////////////////////////////////////////////////
	// contador de bits transmitidos
	/////////////////////////////////////////////////

	Bit_Counter b_c(
		.clk(clk),
		.baud_flag(baud_flag),
		.rst(rst),
		.enable(enable_Baud),
		.N_bit(N_bit)
	);

	/////////////////////////////////////////////////
	// generacion de paridad
	/////////////////////////////////////////////////

	Parity parity(
		.Data(data_in),
		.even(EVEN),
		.odd(ODD),
		.parity_bit(parity_bit)
	);

	/////////////////////////////////////////////////
	// formacion del frame UART
	/////////////////////////////////////////////////

	assign start_bit = 1'b0;
	assign stop_bit  = 1'b1;

	// {stop, stop, parity, data[7:0], start}
	assign data = {stop_bit, stop_bit, parity_bit, data_in, start_bit};

	/////////////////////////////////////////////////
	// registro paralelo-serial
	/////////////////////////////////////////////////

	PISO_REG #(.DW(12)) piso(
		.clk(clk),
		.rst(rst),
		.load_piso(load_piso),
		.shift_piso(shift_piso),
		.baud_flag(baud_flag),
		.data_in(data),
		.serial_out(tx_wr)
	);

	/////////////////////////////////////////////////
	// salida TX (idle = 1)
	/////////////////////////////////////////////////

	assign tx = (!shift_piso) ? 1'b1 : tx_wr;

endmodule