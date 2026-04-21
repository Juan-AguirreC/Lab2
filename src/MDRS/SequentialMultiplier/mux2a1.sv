/*
MODULE: mux2a1.sv

DESCRIPTION: A parameterized 2-to-1 multiplexer.
             This module selects between two DW-bit inputs (a and b)
             based on the value of the selector signal.
             When selector = 0, input 'a' is selected.
             When selector = 1, input 'b' is selected.

AUTHOR: Miguel Aguirre
*/

module mux2a1 
#(
    parameter DW = 5   // Data Width
) 
(
    input  wire [DW-1:0] a,       // Input 0
    input  wire [DW-1:0] b,       // Input 1
    input  wire selector,         // Select signal
    output wire [DW-1:0] result   // Selected output
);

    // If selector = 0 then result = a
    // If selector = 1 then result = b
    assign result = (~{DW{selector}} & a) | ({DW{selector}} & b);
 
endmodule
