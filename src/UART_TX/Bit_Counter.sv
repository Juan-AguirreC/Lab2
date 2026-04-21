/*
Descripcion:
Contador de bits usado en una transmision serial. Incrementa el numero
de bits transmitidos cada vez que se recibe un baud_flag.
*/

/// Autor: Miguel Aguirre

module Bit_Counter
(

    input  logic clk,        // reloj del sistema
    input  logic baud_flag,  // pulso que indica un tiempo de baud
    input  logic rst,        // reset asincrono
    input  logic enable,     // habilita el conteo
    output logic [4:0] N_bit // numero de bits contados

);

always_ff @(posedge clk or negedge rst) begin

    // reset del contador
    if (!rst) begin
        N_bit <= 0;
    end

    // reinicio si el modulo no esta habilitado
    else if (!enable) begin
        N_bit <= 0;
    end

    // incremento del contador
    else if (baud_flag) begin
        N_bit <= N_bit + 1;
    end

end

endmodule