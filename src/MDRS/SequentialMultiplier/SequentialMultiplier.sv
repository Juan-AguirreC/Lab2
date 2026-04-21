/*
MODULE: SequentialMultiplier.sv
DESCRIPTION: Sequential multiplier based in Booth algorithm, can be configured
             to multiply DW bit signed integers, single or double integer multiplication
PARAMETERS: DW allows configuration of input integer size in bits
AUTHORS: Miguel Aguirre, Kenneth Castillo
*/
module SequentialMultiplier #(
    parameter DW = 5
)(
    input  logic clk,
    input  logic rst,
    input  logic square,                 // Calculate data0*data0
    input  logic start,
    input  logic signed [DW-1:0] data0,  // Multiplicand M
    input  logic signed [DW-1:0] data1,  // Multiplier Q (ignored if square='1')
    
    // Unified accumulator interface
    input  logic signed [DW-1:0] unified_A_out,   // A from unified accumulator
    input  logic signed [DW-1:0] unified_Q_out,   // Q from unified accumulator
    input  logic                unified_Q_1_out,  // Q_1 from unified accumulator
    output logic                unified_mult_wen, // Write enable to unified accumulator
    output logic signed [DW-1:0] unified_A_in,    // A to unified accumulator
    output logic signed [DW-1:0] unified_Q_in,    // Q to unified accumulator
    output logic                unified_Q_1_in,   // Q_1 to unified accumulator

    output logic ready,
    output logic [2*DW-1:0] product
);
    
    logic load, shift, reg_en;
    logic clr_counter;
	
    Control #(.DW(DW)) ctrl_inst (
         .clk(clk),
         .rst(rst),
         .start(start),
         .ready(ready),
         .load(load),
         .shift(shift),
         .reg_en(reg_en),
         .clr_counter(clr_counter)
    );

    Datapath #(.DW(DW)) datapath_inst (
        .clk(clk),
        .rst(rst),
        .load(load),
        .shift(shift),
        .reg_en(reg_en),
        .square(square),
        .data0(data0),
        .data1(data1),
        .unified_A_out(unified_A_out),
        .unified_Q_out(unified_Q_out),
        .unified_Q_1_out(unified_Q_1_out),
        .unified_mult_wen(unified_mult_wen),
        .unified_A_in(unified_A_in),
        .unified_Q_in(unified_Q_in),
        .unified_Q_1_in(unified_Q_1_in),
        .product(product)
    );

endmodule
