/*
Descripcion:
Detector de flanco ascendente para la señal Botton. Genera un pulso
(start) de un ciclo de reloj cuando se detecta una transicion de 0 a 1.
*/

/// Autor: Miguel Aguirre

module detector
(
    input  logic clk,
    input  logic Botton, // señal de entrada (boton)
    output logic start   // pulso generado al detectar flanco
);

logic Botton_d; // registro para almacenar el valor previo

always_ff @(posedge clk) begin
    Botton_d <= Botton; // guardar estado anterior

    // deteccion de flanco ascendente
    if (Botton && !Botton_d)
        start <= 1;
    else
        start <= 0;
end

endmodule