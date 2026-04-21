/*
MODULE: Adder.sv
DESCRIPTION: Carry-in adder to allow subtractions (two's complement).
AUTHOR: Miguel Aguirre
*/
module Adder #(
    parameter DW = 5
)(
    input  wire [DW-1:0] A,
    input  wire [DW-1:0] B,
    input  wire cin, // Required for subtraction
    output wire [DW-1:0] SUM,
    output wire          cout // Carry-out for comparison and overflow
);
    // Addition or subtraction.
    // The full result is DW+1 bits, which we split into the sum and carry-out.
    assign {cout, SUM} = A + B + cin;

endmodule