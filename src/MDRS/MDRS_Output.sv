/*
MODULE: MDRS_Output.sv
DESCRIPTION: Captures and forwards the multiplier result/remainder.
             Keeps the last valid output and asserts ready when the result is
             available or when Control is idle.
AUTHOR: Kenneth Castillo
*/
module MDRS_Output #(
    parameter DW = 10
)(
    input  logic            clk,          // System clock
    input  logic            rst,          // Active-low reset
    input  logic            ready_idle,   // Control says system is idle and ready
    input  logic            operation,    // Operation type (00/11=mult/square, 01/10=div/sqrt)
    input  logic            mult_ready,   // Multiplier has produced a valid result
    input  logic            div_ready,    // Divider has produced a valid result
    input  logic [2*DW-1:0] mult_product, // Full multiplier output (high = remainder / sign extension)
    input  logic signed [DW-1:0]   div_quotient, // Division quotient output
    input  logic signed [DW-1:0]   div_remainder,// Division remainder output

    output logic            ready,        // Ready indicates new data or idle state
    output logic [DW-1:0]   result,       // Lower DW bits of the current result
    output logic [DW-1:0]   remainder     // Upper DW bits of the current result
);

    // Latched storage for the last valid result and remainder
    logic [DW-1:0] result_reg;
    logic [DW-1:0] remainder_reg;
    logic result_ready; // Indicates a new valid result is available this cycle
    logic ready_combined_last; // Single FF for edge detection instead of separate mult_ready_last and div_ready_last

    // The multiplier and divider ready signals are mutually exclusive (only one is active).
    // We detect the rising edge of whichever is active using a single edge detector.
    // This saves 1 FF compared to having separate ready_last registers for each.
    assign result_ready = (mult_ready && div_ready) && !ready_combined_last;

    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            ready_combined_last <= 1'b0;
        end else begin
            ready_combined_last <= mult_ready && div_ready;
        end
    end

    logic [DW-1:0] result_in;
    logic [DW-1:0] remainder_in;
    logic overflow;

    assign overflow = mult_ready && operation == 0 && (mult_product[2*DW-1:DW] != {DW{mult_product[DW-1]}});

    // Select which source has valid data based on which operation completed
    // mult_ready or div_ready will be asserted (never both)
    assign result_in = (mult_ready && operation == 0) ? 
                   (overflow ? {DW{1'b1}} : mult_product[DW-1:0]) :
                   (div_ready && operation == 1) ? div_quotient :
                   result_reg;

    assign remainder_in = (mult_ready && operation == 0) ? 
                      (overflow ? {DW{1'b1}} : 10'b0) :
                      (div_ready && operation == 1) ? div_remainder :
                      remainder_reg;

    RegisterNbit #(.WIDTH(DW)) result_reg_inst (
        .clk(clk),
        .rst(rst),
        .in(result_ready),
        .d(result_in),
        .q(result_reg)
    );

    RegisterNbit #(.WIDTH(DW)) remainder_reg_inst (
        .clk(clk),
        .rst(rst),
        .in(result_ready),
        .d(remainder_in),
        .q(remainder_reg)
    );

    // Output bypasses the register only on the exact cycle the result is ready,
    // otherwise it rigidly maintains the latched value during IDLE/LOAD/CALC.
    assign result = result_ready ? result_in : result_reg;
    assign remainder = result_ready ? remainder_in : remainder_reg;

    // Ready indicates either system is idle or a valid result is available
    assign ready = (ready_idle || result_ready);

endmodule
