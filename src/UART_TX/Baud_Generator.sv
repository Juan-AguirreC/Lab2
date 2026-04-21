/*
Descripcion:
Generador de baud que produce un pulso (baud_flag) cada BAUD_CYCLES
ciclos de reloj cuando el modulo esta habilitado.
*/

/// Autor: Miguel Aguirre

module Baud_Generator
#(
    parameter BAUD_CYCLES = 5
)
(
    input  logic enable_Baud, // habilita el generador
    input  logic clk,         // reloj del sistema
    input  logic rst,         // reset asincrono
    output logic baud_flag    // pulso de baud
);

logic [10:0] cycles; // contador interno

// contador

always_ff @(posedge clk or negedge rst) begin

    // reset del contador
    if (!rst) begin
        cycles <= 0;
    end
    // reinicio si se deshabilita
    else if (!enable_Baud) begin
        cycles <= 0;
    end
    // reinicio al alcanzar el numero de ciclos
    else if (cycles >= BAUD_CYCLES-1) begin
        cycles <= 0;
    end
    // incremento normal
    else begin
        cycles <= cycles + 1;
    end

end

// generacion del pulso de baud

always_ff @(posedge clk or negedge rst) begin

    if (!rst)
        baud_flag <= 0;
    else if (cycles == BAUD_CYCLES-1) // pulso cuando termina el conteo
        baud_flag <= 1;
    else
        baud_flag <= 0;
end

endmodule