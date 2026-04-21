//==============================================================
// Module: DivSqrt
// Description:
//   Unified sequential unit for Division and Square Root.
//   External subtraction (acc_next - operand)
//   op = 0 -> Division
//   op = 1 -> Square Root
//
// Author: Miguel Aguirre
//==============================================================

module DivSqrt
#(
    parameter DW = 10
)
(
    input  logic clk, rst,

    // Control
    input  logic load,
    input  logic enable,
    input  logic op,

    // External ALU
    input  logic [DW:0] operation_result,
    input  logic        alu_carry_out, // Carry from external ALU (used for comparison)

    // Inputs
    input  logic [DW-1:0] A, B,
    
    // Unified accumulator interface (divider-mode storage)
    input  logic [DW:0]   unified_acc_in,
    input  logic [DW-1:0] unified_res_in,
    output logic          unified_div_wen,
    output logic [DW:0]   unified_acc_out,
    output logic [DW-1:0] unified_res_out,

    // Outputs
    output logic [DW-1:0] result,
    output logic [DW-1:0] remainder,
    output logic [DW:0] acc_next_out,
    output logic [DW:0] operand_out,
    output logic done,
    output logic error
);

    //==========================================================
    // Registers
    //==========================================================
    // acc and res storage moved to unified accumulator (divider-mode)
    // Remaining control register:
    logic [$clog2(DW+1)-1:0] counter;
    logic op_reg;

    //==========================================================
    // Internal signals
    //==========================================================
    logic new_bit;
    logic [1:0] new_bits;
    logic [DW:0] trial;
    logic [DW:0] operand;
    logic [DW:0] acc_next;

    //==========================================================
    // Combinational: operand and inputs
    //==========================================================
    always_comb begin
        new_bit  = 0;
        new_bits = 0;
        trial    = 0;
        operand  = 0;

        if(op_reg == 0) begin
            // DIVISION
            new_bit = A[DW-1-counter];
            operand = B;
        end 
        else begin
            // SQUARE ROOT
            new_bits = A[DW-1 - 2*counter -: 2];
            trial    = (unified_res_in << 2) | 1;
            operand  = trial;
        end
    end

    //==========================================================
    // Combinational: acc_next (FIX)
    //==========================================================
    always_comb begin
        if(op_reg) begin
            acc_next = {unified_acc_in[DW-2:0], new_bits};
        end else begin
            acc_next = {unified_acc_in[DW-1:0], new_bit};
        end
    end

    //==========================================================
    // Internal signals for next state
    //==========================================================
    logic [DW:0] next_acc;
    logic [DW-1:0] next_res;
    logic state_update;

    //==========================================================
    // Combinational: compute next acc and res values
    //==========================================================
    always_comb begin
        next_acc = unified_acc_in;  // default: hold current value
        next_res = unified_res_in;  // default: hold current value
        state_update = 1'b0;
        
        // The comparison 'acc_next >= operand' is now performed by the external ALU.
        // For an unsigned comparison A >= B, the carry-out of (A - B) will be 1.
        // This removes the implicit subtractor that the '>=' operator would create.
        if(alu_carry_out) begin
            next_acc = operation_result;  // external subtraction result
            next_res = {unified_res_in[DW-2:0], 1'b1};
        end else begin
            next_acc = acc_next;
            next_res = {unified_res_in[DW-2:0], 1'b0};
        end
        
        state_update = (enable && !done && !error);
    end
    
    // Drive unified accumulator interface
    assign unified_div_wen = load | state_update;
    assign unified_acc_out = (load) ? '0 : next_acc;
    assign unified_res_out = (load) ? '0 : next_res;

    //==========================================================
    // Sequential: counter only (control logic)
    //==========================================================
    always_ff @(posedge clk or negedge rst) begin
        if(!rst) begin
            counter <= DW;
            op_reg  <= 1'b0;
        end 
        else begin
            if(load) begin
                counter <= 0;
                op_reg  <= op;
            end
            else if(enable && !done && !error) begin
                counter <= counter + 1;
            end
        end
    end

    //==========================================================
    // Outputs for external ALU
    //==========================================================
    assign acc_next_out = acc_next;
    assign operand_out  = ~operand;

    //==========================================================
    // Done & Error
    //==========================================================
    assign error = (op_reg == 0) ? (B == 0 && counter >= DW && enable) : (A[DW-1] == 1 && counter >= (DW+1)/2);
           
    assign done = (counter == DW || error) || ((op_reg == 1) ? (counter == (DW+1)/2) : 1'b0);

    //==========================================================
    // Final outputs
    //==========================================================
    assign result    = (error) ? '1 : unified_res_in;
    assign remainder = (error) ? '1 : unified_acc_in[DW-1:0];

endmodule
