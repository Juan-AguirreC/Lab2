/*
MODULE: Control.sv
DESCRIPTION: Finite state machine (FSM) of 3 states that coordinates
             the Booth algorithm operation: waits for start (IDLE),
             loads operands (LOAD), and performs the calculation cycles (CALC).
AUTHOR: Miguel Aguirre
*/
module Control #(
    parameter DW = 5 // Operand width in bits
)(
    input  logic clk,
    input  logic rst,   // Active-low reset (negedge)
    input  logic start, // Start operation pulse

    output logic ready,       // '1' when the module is ready to receive operands
    output logic load,        // '1' during 1 cycle to load operands in registers
    output logic shift,       // '1' during CALC to enable Booth shifts
    output logic reg_en,      // Register enable
    output logic clr_counter  // '1' in LOAD to reset the counter of iterations
);
    import MDRS_pkg::*;

    logic in;   // Iteration counter enable
    logic flag; // '1' when the counter reaches DW iterations (end of CALC)

    // Iteration counter instance: counts DW cycles in CALC state
    Counter #(.DW(DW)) counter_inst (
        .clk(clk),
        .rst(rst),
        .in(in),
        .clr(clr_counter),
        .flag(flag)
    );

    alg_state_t state, next_state;

    // State register: synchronous update with active-low asynchronous reset
    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            state <= ALG_IDLE;
        end
        else begin
            state <= next_state;
        end
    end

    // Next-state logic
    always_comb begin
        next_state = state; // By default, remain in the current state

        case (state)
            ALG_IDLE: if (start) next_state = CALC; // Start operation and begin CALC on the following cycle
            CALC: if (flag)  next_state = ALG_IDLE; // End after DW iterations
        endcase
    end

    // Output logic (Moore): all signals inactive by default
    always_comb begin
        load        = 0;
        shift       = 0;
        ready       = 0;
        in          = 0;
        clr_counter = 0;

        case (state)
            ALG_IDLE: begin
                ready = 1'b1; // System available only when not starting a new operation
                if (start) begin
                    load        = 1; // Enables operand loading in the same cycle as the start pulse
                    clr_counter = 1; // Resets counter before starting CALC
                end
            end

            CALC: begin
                ready       = 1'b0; // System is not available
                shift = 1; // Enables shifting in the Booth datapath
                in    = 1; // Advances the iteration counter
            end
        endcase
    end

    assign reg_en = load | shift; // Registers are enabled during LOAD and CALC states

endmodule