/*
MODULE: SignManage.sv
DESCRIPTION: Signed division wrapper using DivSqrt module.
             Handles sign conversion, supplies only positive values to DivSqrt,
             and returns correct re-signed results.
AUTHOR: Kenneth Castillo
*/
module SignManage #(
    parameter DW = 10
)(
    input  logic                 clk,
    input  logic                 rst,
    input  logic                 load,
    input  logic                 enable,
    input  logic                 operation, // 0 for division, 1 for square root
    input  logic signed [DW-1:0] dividend,
    input  logic signed [DW-1:0] divisor,
    
    // Unified accumulator interface
    input  logic [DW:0]          unified_acc_in,  // ACC from unified accumulator
    input  logic [DW-1:0]        unified_res_in,  // RES from unified accumulator
    output logic                 unified_div_wen, // Write enable to unified accumulator
    output logic [DW:0]          unified_acc_out, // ACC to unified accumulator
    output logic [DW-1:0]        unified_res_out, // RES to unified accumulator

    output logic signed [DW-1:0] quotient,
    output logic signed [DW-1:0] remainder,
    output logic                 done,
    output logic                 div_by_zero
);

    // Sign extraction
    logic dividend_sign, divisor_sign;
    logic [DW-1:0] dividend_abs, divisor_abs;
    logic [DW-1:0] quotient_unsigned, remainder_unsigned;
    logic done_unsigned, error_unsigned;
    
    // Extract signs (MSB is sign bit for signed numbers)
    assign dividend_sign = error_unsigned ? 1'b0 : dividend[DW-1];
    assign divisor_sign = operation ? 1'b0 : divisor[DW-1];
    
    // Convert to absolute values using two's complement
    assign dividend_abs = operation ? dividend : (dividend_sign ? (~dividend + 1'b1) : dividend);
    assign divisor_abs = divisor_sign ? (~divisor + 1'b1) : divisor;

    // Internal signals for external ALU (subtraction unit)
    logic [DW:0] acc_next_out, operand_out;
    logic [DW:0] operation_result;
    logic        alu_carry_out_div;
    
    // External ALU: Subtraction (acc_next - operand)
    // operand_out is negated by DivSqrt, so we add: acc_next + (~operand) + 1
    // We capture the carry-out to use for the comparison in DivSqrt.
    assign {alu_carry_out_div, operation_result} = acc_next_out + operand_out + 1'b1;

    // DivSqrt instance: operates on unsigned (absolute) values
    // op=0 selects division mode
    DivSqrt #(.DW(DW)) divsqrt_inst (
        .clk(clk),
        .rst(rst),
        .load(load),
        .enable(enable),
        .op(operation),     // Select operation mode
        .A(dividend_abs),    // Supply only positive dividend
        .B(divisor_abs),     // Supply only positive divisor
        .operation_result(operation_result),  // Result of external subtraction
        .alu_carry_out(alu_carry_out_div),
        .unified_acc_in(unified_acc_in),
        .unified_res_in(unified_res_in),
        .unified_div_wen(unified_div_wen),
        .unified_acc_out(unified_acc_out),
        .unified_res_out(unified_res_out),
        .acc_next_out(acc_next_out),  // Values for external ALU
        .operand_out(operand_out),    // Negated operand for ALU
        .result(quotient_unsigned),
        .remainder(remainder_unsigned),
        .done(done_unsigned),
        .error(error_unsigned)
    );

    // Apply correct sign to quotient
    // Quotient is negative if signs differ, positive if same
    assign quotient = (dividend_sign ^ divisor_sign && quotient_unsigned) ? 
                      (~quotient_unsigned + 1'b1) : quotient_unsigned;
    
    // Apply dividend sign to remainder
    // Remainder has same sign as dividend
    assign remainder = (dividend_sign && remainder_unsigned) ? 
                       (~remainder_unsigned + 1'b1) : remainder_unsigned;
    
    // Pass through done signal
    assign done = done_unsigned;
    
    // Pass through error (division by zero)
    assign div_by_zero = error_unsigned;

endmodule