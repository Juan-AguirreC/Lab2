/*
MODULE: Datapath.sv
DESCRIPTION: Datapath for Sequential multiplier based in Booth algorithm.
             Contains registers, ALU, shifting logic, and operand selectors.
AUTHORS: Miguel Aguirre, Kenneth Castillo
*/
module Datapath #(
    parameter DW = 5
)(
    input  logic clk,
    input  logic rst,
    input  logic load,
    input  logic shift,
    input  logic reg_en,                // Register enable LOAD or CALC active
    input  logic square,                 // Calculate data0*data0
    input  logic signed [DW-1:0] data0,  // Multiplicand M
    input  logic signed [DW-1:0] data1,  // Multiplier Q (ignored if square='1')
    
    // Unified accumulator interface
    input  logic signed [DW-1:0] unified_A_out,    // A from unified accumulator
    input  logic signed [DW-1:0] unified_Q_out,    // Q from unified accumulator
    input  logic                unified_Q_1_out,   // Q_1 from unified accumulator
    output logic                unified_mult_wen,  // Write enable to unified accumulator
    output logic signed [DW-1:0] unified_A_in,     // A to unified accumulator
    output logic signed [DW-1:0] unified_Q_in,     // Q to unified accumulator
    output logic                unified_Q_1_in,    // Q_1 to unified accumulator
    
    output logic signed [2*DW-1:0] product
);

    logic signed [DW-1:0] data1_wr; // Effective multiplier (data1 or data0 based on 'square' input)

    // Local calculation registers (remapped to unified accumulator)
    logic signed [DW-1:0] A_q, A_d;    // Accumulator (from unified)
    logic signed [DW-1:0] Q_q, Q_d;    // Multiplier (from unified)
    logic Q_1_q, Q_1_d;                // Bit extended Q[-1] (from unified)

    logic signed [DW-1:0] M_ext;        // Multiplicand

    logic signed [DW:0] alu_out;        // Result
    logic signed [DW:0] alu_operand_b;  // Operand B for the ALU (6 bits)
    logic signed [DW:0] A_extended;     // Sign extension of A (6 bits)
    logic               alu_cin;
    logic               alu_cout;           // Carry-out from the ALU
    logic               booth_op;   // '1' when Q[0] is different from Q[-1] (Booth ALU operation active)
    logic               booth_sub;  // '1' when subtract M is required (Q[0]=1, Q[-1]=0)

    logic signed [2*DW+1:0] shift_temp; // Temporary for arithmetic shift
    
    // =====================================================================
    // Unified Accumulator Interface: Continuously read current state
    // =====================================================================
    assign A_q = unified_A_out;
    assign Q_q = unified_Q_out;
    assign Q_1_q = unified_Q_1_out;
    
    // Write interface: pass desired next state to unified accumulator
    assign unified_mult_wen = reg_en;
    assign unified_A_in = A_d;
    assign unified_Q_in = Q_d;
    assign unified_Q_1_in = Q_1_d;

    // Selects the multiplier: data1 (normal) or data0 (square mode)
    mux2a1 #(.DW(DW)) Calculus(
        .a(data1),      
        .b(data0),
        .selector(square),
        .result(data1_wr)
    );

    assign M_ext  = data0;        // Constant multiplicand throughout the operation

    assign booth_op  = (Q_q[0] ^ Q_1_q);   // There is an operation if the bit pair differs
    assign booth_sub = (Q_q[0] & ~Q_1_q);  // Subtract M when the pair is "10"

    assign A_extended = {A_q[DW-1], A_q}; // Sign extension of A to DW+1 bits

    // Select operand B: 0 (no-op), +M (add), or −M (subtract with two's complement)
    always_comb begin
        if (!booth_op) begin
            alu_operand_b = '0;
        end
        else if (booth_sub) begin
            alu_operand_b = ~{M_ext[DW-1], M_ext};
        end
        else begin
            alu_operand_b = {M_ext[DW-1], M_ext};
        end
    end

    assign alu_cin = booth_sub; // Cin=1 completes the two's complement subtraction

    Adder #(.DW(DW+1)) ALU (
        .A(A_extended),
        .B(alu_operand_b),
        .cin(alu_cin),
        .SUM(alu_out),
        .cout(alu_cout) // Terminate the carry-out port to fix the warning
    );

    always_comb begin
        A_d   = A_q;
        Q_d   = Q_q;
        Q_1_d = Q_1_q;
        shift_temp = '0;

        if (load) begin
            A_d   = '0;       // Clear accumulator
            Q_d   = data1_wr; // Load effective multiplier
            Q_1_d = 1'b0;     // Q[-1] starts at 0
        end
        else if (shift) begin
            shift_temp = $signed({alu_out, Q_q, Q_1_q}) >>> 1;
            
            // Assign by trimming the extra MSB bit that is no longer needed after the shift
            // shift_temp has indices [11:0]. 
            // We want A (5 bits), Q (5 bits), Q1 (1 bit) = 11 total bits.
            // We take bits [10:0].
            {A_d, Q_d, Q_1_d} = shift_temp[2*DW:0];
        end
    end

    // NOTE: A_reg, Q_reg, Q1_reg instantiations removed - now using unified accumulator
    // The register update logic (A_d, Q_d, Q_1_d computation) remains unchanged.
    // Write to unified accumulator via unified_mult_wen and input interfaces.

    assign product = {A_q, Q_q}; // Full 2*DW-bit final result

endmodule
