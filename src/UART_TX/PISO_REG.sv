/*
Descripcion:
Registro paralelo-a-serial (PISO). Permite cargar un dato paralelo
y desplazarlo bit a bit para transmitirlo de forma serial.
*/

/// Autor: Miguel Aguirre

module PISO_REG
#(
    parameter DW = 8
)
(
    input  logic clk,
    input  logic rst,
    input  logic load_piso,   // carga paralela
    input  logic shift_piso,  // habilita desplazamiento
    input  logic baud_flag,   // pulso de baud
    input  logic [DW-1:0] data_in,
    output logic serial_out   // salida serial
);

logic [DW-1:0] shift_reg; // registro de desplazamiento

/////////////////////////////////////////////////
// Registro
/////////////////////////////////////////////////

always_ff @(posedge clk or negedge rst) begin

    // reset del registro
    if (!rst) begin
        shift_reg <= 0;
    end

    // carga del dato paralelo
    else if (load_piso) begin
        shift_reg <= data_in;
    end

    // desplazamiento en cada pulso de baud
    else if (shift_piso && baud_flag) begin
        shift_reg <= {1'b0, shift_reg[DW-1:1]};
    end

end

/////////////////////////////////////////////////
// salida serial
/////////////////////////////////////////////////

// se transmite el bit menos significativo
assign serial_out = shift_reg[0];

endmodule