/*
MODULE: RegisterNbit.sv
DESCRIPTION: A parameterized N-bit register based on a type D FlipFlop.
                Stores data on the rising edge of clk when enabled.
AUTHOR: Kenneth Castillo
*/
module RegisterNbit #(
    parameter WIDTH = 5
)(
    input  logic clk,
    input  logic rst,  // Active-low asynchronous reset
    input  logic in,   // Enable signal
    input  logic [WIDTH-1:0] d, // Data input
    output logic [WIDTH-1:0] q  // Data output
);

always_ff @(posedge clk or negedge rst) begin
    if (!rst) begin
        q <= '0; // Fills the bus with zeros
    end
    else if (in) begin
        q <= d;
    end
    // Last value is maintained implicitly
end

endmodule