/*
MODULE: MDRS.sv
DESCRIPTION: Top-level module for Multiply / Divide / Square operations.
             Instantiates SequentialMultiplier and SignManage, routing the
             selected operation results to the shared DW-bit result and remainder outputs.
AUTHORS: Miguel Aguirre, Kenneth Castillo
*/
module MDRS #(
    parameter DW = 10
)(
    input  logic          clk,
    input  logic          rst,
    input  logic [1:0]    operation,
    input  logic [DW-1:0] data,
    input  logic          start,
    input  logic          load,

    output logic [DW-1:0] result,
    output logic [DW-1:0] remainder,
    output logic          loadX,
    output logic          loadY,
    output logic          ready,
    output logic          error
);

    logic                   ready_idle;
    logic                   mult_ready;
    logic                   div_ready;
    logic                   operation_done;
    logic                   mult_start;
    logic                   div_load;
    logic                   div_enable;
    logic                   square;
    logic signed [DW-1:0]   mult_data0;
    logic signed [DW-1:0]   mult_data1;
    logic signed [DW-1:0]   x_q;
    logic signed [DW-1:0]   y_q;
    logic [2*DW-1:0]        mult_product;
    logic signed [DW-1:0]   div_quotient;
    logic signed [DW-1:0]   div_remainder;
    logic                   div_by_zero;
    logic                   error_control;
    logic [1:0]             active_op;
    
    // Unified accumulator signals
    logic signed [DW-1:0]   unified_A_out;
    logic signed [DW-1:0]   unified_Q_out;
    logic                   unified_Q_1_out;
    logic                   unified_mult_wen;
    logic signed [DW-1:0]   unified_A_in;
    logic signed [DW-1:0]   unified_Q_in;
    logic                   unified_Q_1_in;
    logic [DW:0]            unified_acc_in;
    logic [DW-1:0]          unified_res_in;
    logic                   unified_div_wen;
    logic [DW:0]            unified_acc_out;
    logic [DW-1:0]          unified_res_out;
    logic                   posible_error;

    assign operation_done = ((active_op == 2'b00) || (active_op == 2'b11)) ? mult_ready : div_ready;

    assign posible_error = result == {DW{1'b1}} && remainder == {DW{1'b1}};

    assign error = (active_op == 2'b00 && posible_error) ? 1'b1 : 
                    (active_op == 2'b01 && posible_error && (y_q == 0)) ? 1'b1 : 
                    (active_op == 2'b10 && posible_error && (x_q == 0 || x_q[DW-1] == 1)) ? 1'b1 : 
                    (active_op == 2'b11 && posible_error) ? 1'b1 : 
                                                            1'b0 ;


    MDRS_Control #(.DW(DW)) mdrs_control_inst (
        .clk(clk),
        .rst(rst),
        .start(start),
        .load(load),
        .operation(operation),
        .data(data),
        .operation_done(operation_done),
        .loadX(loadX),
        .loadY(loadY),
        .ready_idle(ready_idle),
        .error(error_control),
        .div_load(div_load),
        .div_enable(div_enable),
        .mult_start(mult_start),
        .square(square),
        .mult_data0(mult_data0),
        .mult_data1(mult_data1),
        .x_q(x_q),
        .y_q(y_q),
        .active_op(active_op)
    );

    // Unified 21-bit accumulator shared between multiplier and divider
    UnifiedAccumulator #(.DW(DW)) unified_accumulator_inst (
        .clk(clk),
        .rst(rst),
        
        // Multiplier-side write port
        .mult_wen(unified_mult_wen),
        .mult_A_in(unified_A_in),
        .mult_Q_in(unified_Q_in),
        .mult_Q_1_in(unified_Q_1_in),
        
        // Divider-side write port
        .div_wen(unified_div_wen),
        .div_acc_in(unified_acc_out),
        .div_res_in(unified_res_out),
        
        // Multiplier-side read port
        .mult_A_out(unified_A_out),
        .mult_Q_out(unified_Q_out),
        .mult_Q_1_out(unified_Q_1_out),
        
        // Divider-side read port
        .div_acc_out(unified_acc_in),
        .div_res_out(unified_res_in)
    );

    SequentialMultiplier #(.DW(DW)) sequential_multiplier_inst (
        .clk(clk),
        .rst(rst),
        .square(square),
        .start(mult_start),
        .data0(mult_data0),
        .data1(mult_data1),
        .unified_A_out(unified_A_out),
        .unified_Q_out(unified_Q_out),
        .unified_Q_1_out(unified_Q_1_out),
        .unified_mult_wen(unified_mult_wen),
        .unified_A_in(unified_A_in),
        .unified_Q_in(unified_Q_in),
        .unified_Q_1_in(unified_Q_1_in),
        .ready(mult_ready),
        .product(mult_product)
    );

    SignManage #(.DW(DW)) division_inst (
        .clk(clk),
        .rst(rst),
        .load(div_load),
        .enable(div_enable),
        .operation((active_op[1] ^ active_op[0]) ? active_op[1] : 1'b0), // Pass the square root bit to select mode
        .dividend(mult_data0),
        .divisor(mult_data1),
        .unified_acc_in(unified_acc_in),
        .unified_res_in(unified_res_in),
        .unified_div_wen(unified_div_wen),
        .unified_acc_out(unified_acc_out),
        .unified_res_out(unified_res_out),
        .quotient(div_quotient),
        .remainder(div_remainder),
        .done(div_ready),
        .div_by_zero(div_by_zero)
    );

    MDRS_Output #(.DW(DW)) output_inst (
        .clk(clk),
        .rst(rst),
        .ready_idle(ready_idle),
        .operation(active_op[1]^active_op[0]), // Map 00/11 to 0 (mult/square) and 01/10 to 1 (div/sqrt)
        .mult_ready(mult_ready),
        .div_ready(div_ready),
        .mult_product(mult_product),
        .div_quotient(div_quotient),
        .div_remainder(div_remainder),
        .ready(ready),
        .result(result),
        .remainder(remainder)
    );

endmodule