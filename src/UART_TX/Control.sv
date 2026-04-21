/*
Descripcion:
Maquina de estados que controla la transmision serial. Maneja la carga
de datos, el desplazamiento del registro y la habilitacion del generador
de baud durante la transmision.
*/

/// Autor: Miguel Aguirre

module UART_TX_Control
(

	input logic rst, clk, start,
	input logic [4:0] N_bit,
	output logic load_piso, enable_Baud, shift_piso, ready

);

// estados de la FSM
typedef enum logic [1:0] { 
	IDLE,
	LOAD,
	SHIFT
} state_t;

state_t state, next_state;

/////////////////////////////////////////////////
// Registro de estado
/////////////////////////////////////////////////

always_ff @(posedge clk or negedge rst) begin
    if (!rst)
        state <= IDLE;
    else
        state <= next_state;
end

/////////////////////////////////////////////////
// Logica de transicion de estados
/////////////////////////////////////////////////

always_comb begin
    next_state = state;

    case(state)
        IDLE:
            if (start)
                next_state = LOAD;

        LOAD:
			if (N_bit == 0)
            	next_state = SHIFT;

        SHIFT:
			if (N_bit == 11)
            	next_state = IDLE;
    endcase

end

/////////////////////////////////////////////////
// Logica de salidas
/////////////////////////////////////////////////

always_comb begin

	// valores por defecto
	load_piso = 0;
	enable_Baud = 0;
	shift_piso = 0;
	ready = 0;

    case(state)

        // sistema listo para iniciar transmision
        IDLE: begin
			ready = 1;
		end

		// carga del registro paralelo-serial
		LOAD: begin
			load_piso = 1;
			enable_Baud = 1;
		end

		// desplazamiento de los bits transmitidos
		SHIFT: begin
			shift_piso = 1;
			enable_Baud = 1;
		end

    endcase
end

endmodule