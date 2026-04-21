/*
MODULE: UnifiedAccumulator.sv
DESCRIPTION: Unified 21-bit accumulator storage for both multiplier and divider/sqrt.
             
             Both units are mutually exclusive by design (MDRS_Control ensures only
             one operation is active at a time), so the same 21-bit storage can be
             reused, eliminating the need for separate 21-bit accumulators in each unit.
             
LAYOUT: Multiplier mode: unified_acc[20:11]=A_q[9:0], unified_acc[10:1]=Q_q[9:0], unified_acc[0]=Q_1_q
        Divider mode:     unified_acc[20:10]=acc[10:0], unified_acc[9:0]=res[9:0]

AUTHOR: Kenneth Castillo
*/
module UnifiedAccumulator #(
    parameter DW = 10
)(
    input  logic                clk,
    input  logic                rst,            // Active-low asynchronous reset
    
    // Multiplier-side write port
    input  logic                mult_wen,       // Multiplier write enable
    input  logic signed [DW-1:0] mult_A_in,    // A register input
    input  logic signed [DW-1:0] mult_Q_in,    // Q register input
    input  logic                mult_Q_1_in,   // Q_1 register input
    
    // Divider-side write port  
    input  logic                div_wen,       // Divider write enable
    input  logic [DW:0]         div_acc_in,    // ACC register input (11 bits)
    input  logic [DW-1:0]       div_res_in,    // RES register input (10 bits)
    
    // Multiplier-side read port (combinational)
    output logic signed [DW-1:0] mult_A_out,   // A register output
    output logic signed [DW-1:0] mult_Q_out,   // Q register output
    output logic                mult_Q_1_out,  // Q_1 register output
    
    // Divider-side read port (combinational)
    output logic [DW:0]         div_acc_out,   // ACC register output (11 bits)
    output logic [DW-1:0]       div_res_out    // RES register output (10 bits)
);

    // 21-bit unified accumulator storage
    logic [2*DW:0] unified_acc;

    // =====================================================================
    // Combinational Read Outputs (always available)
    // =====================================================================
    
    // Multiplier outputs: {A[9:0], Q[9:0], Q_1}
    assign mult_A_out   = $signed(unified_acc[2*DW : DW+1]);
    assign mult_Q_out   = $signed(unified_acc[DW : 1]);
    assign mult_Q_1_out = unified_acc[0];               // bit [0]
    
    // Divider outputs: {acc[10:0], res[9:0]}
    assign div_acc_out  = unified_acc[2*DW : DW];
    assign div_res_out  = unified_acc[DW-1 : 0];

    // =====================================================================
    // Sequential: Unified accumulator updates (write port arbitration)
    // =====================================================================
    
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            unified_acc <= 21'b0;
        end
        else if (mult_wen) begin
            // Multiplier writes: pack {A[9:0], Q[9:0], Q_1}
            unified_acc <= {mult_A_in, mult_Q_in, mult_Q_1_in};
        end
        else if (div_wen) begin
            // Divider writes: pack {acc[10:0], res[9:0]}
            // Note: Only 20 bits used from 21-bit storage, bit[0] unused in div mode
            unified_acc <= {div_acc_in, div_res_in};
        end
        // else: hold current value
    end

endmodule
