/*
MODULE: Counter.sv
DESCRIPTION: One-Hot iteration counter (shift register) for the Booth FSM.
             Instead of incrementing an integer, it shifts a single '1' bit toward the left
             each enabled cycle. The flag activates when the bit reaches the MSB,
             indicating that DW iterations have completed.
AUTHOR: Kenneth Castillo
*/
module Counter #(
    parameter DW = 5 // Number of iterations to count (= operand width)
)(
    input  logic clk,
    input  logic rst, // Active-low asynchronous reset
    input  logic in,  // Enables the shift (active during CALC state)
    input  logic clr, // Synchronous reset: resets the pattern at the start of each operation
    output logic flag // '1' when the bit One-Hot reaches the MSB (DW iterations completed)
);

    // Register of shift One-Hot of DW bits
    // Represents the count progress without using an adder:
    //   Cycle 0 (init): 00001
    //   Cycle 1:        00010
    //   Cycle 2:        00100
    //   Cycle 3:        01000
    //   Cycle 4:        10000  → flag = 1
    logic [DW-1:0] shift_reg;

    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            // Asynchronous reset: places the '1' bit at the LSB to start counting
            shift_reg <= {{DW-1{1'b0}}, 1'b1}; // Ex. DW=5 → 00001
        end
        else if (clr) begin
            // Synchronous reset (Control signal in LOAD state): prepares the counter
            // before starting a new Booth calculation
            shift_reg <= {{DW-1{1'b0}}, 1'b1}; // Ej. DW=5 → 00001
        end
        else if (in) begin
            // Shift left by one position each CALC cycle
            // This is a wiring shift, not an arithmetic addition
            shift_reg <= {shift_reg[DW-2:0], 1'b0};
        end
    end

    // Flag active when the '1' bit reaches the MSB: DW iterations completed
    assign flag = shift_reg[DW-1];

endmodule