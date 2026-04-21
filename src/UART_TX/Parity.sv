/*
Descripcion:
Modulo combinacional que genera el bit de paridad para un dato de 8 bits.
Puede operar en modo paridad par (even) o paridad impar (odd).
*/

/// Autor: Miguel Aguirre

module Parity
(

	input logic [7:0] Data,   // dato de entrada
	input logic even, odd,    // seleccion de tipo de paridad
	output logic parity_bit   // bit de paridad generado

);

	logic [3:0] total_bits;

	// conteo de bits en 1
	assign total_bits = Data[0] + Data[1] + Data[2] + Data[3] +
	                    Data[4] + Data[5] + Data[6] + Data[7];

	always_comb begin
	
		// paridad par
		if (even) begin
			if (total_bits == 1 || total_bits == 3 || total_bits == 5 || total_bits == 7)
				parity_bit = 1;
			else
				parity_bit = 0;

		// paridad impar
		end else if (odd) begin
			if (total_bits == 1 || total_bits == 3 || total_bits == 5 || total_bits == 7)
				parity_bit = 0;
			else
				parity_bit = 1;

		end else
			parity_bit = 1;
	end

endmodule