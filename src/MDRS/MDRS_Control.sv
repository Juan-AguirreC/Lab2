/*
MODULE: MDRS_Control.sv
DESCRIPTION: Input sequencer and operand capture for MDRS.
             Handles start/load edge detection, operation selection,
             operand loading, and the transition into multiply BUSY.
AUTHOR: Kenneth Castillo
*/
module MDRS_Control #(
    parameter DW = 10
)(
    input  logic                  clk,
    input  logic                  rst,
    input  logic                  start,
    input  logic                  load,
    input  logic [1:0]            operation,
    input  logic signed [DW-1:0]  data,
    input  logic                  operation_done,

    output logic                  loadX,
    output logic                  loadY,
    output logic                  ready_idle,
    output logic                  error,
    output logic                  div_load,
    output logic                  div_enable,
    output logic                  mult_start,
    output logic                  square,
    output logic signed [DW-1:0]  mult_data0,
    output logic signed [DW-1:0]  mult_data1,
    output logic signed [DW-1:0]  x_q,
    output logic signed [DW-1:0]  y_q,
    output logic [1:0]            active_op
);
    import MDRS_pkg::*;

    ctrl_state_t                state;
    logic [1:0]                 op_reg;

    assign loadX = (state == LOAD_X);
    assign loadY = (state == LOAD_Y);
    assign ready_idle = state == CTRL_IDLE;
    assign div_load = (state == LOAD_Y && load && loadY && op_reg == 2'b01) || (state == LOAD_X && load && loadX && op_reg == 2'b10);
    assign div_enable = (state == BUSY && op_reg == 2'b01) || (state == BUSY && op_reg == 2'b10);

    assign square = (op_reg == 2'b11);
    assign active_op = op_reg; // Export the safely latched operation

    // During LOAD_X/LOAD_Y, pass the input data directly into the multiplier
    // so it can start with the newly loaded operand in the same cycle.
    // Otherwise continue using the registered operand value.
    // NOTE: We condition on state only (not load) to avoid glitches when load
    // signal transitions at the same time state updates. The external load signal
    // management ensures data is valid whenever we're in LOAD_X/LOAD_Y states.
    assign mult_data0 = (loadX) ? $signed(data) : $signed(x_q);
    assign mult_data1 = (loadY) ? $signed(data) : $signed(y_q);

    // Generate the multiplier start pulse on the cycle where the final load
    // edge occurs for the selected operation.
    assign mult_start = ((load && loadY) && op_reg == 2'b00)
                     || ((load && loadX) && op_reg == 2'b11);

    RegisterNbit #(.WIDTH(DW)) x_reg_inst (
        .clk(clk),
        .rst(rst),
        .in(load && loadX),
        .d(data),
        .q(x_q)
    );

    RegisterNbit #(.WIDTH(DW)) y_reg_inst (
        .clk(clk),
        .rst(rst),
        .in(load && loadY),
        .d(data),
        .q(y_q)
    );

    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            state        <= CTRL_IDLE;
            op_reg       <= 2'b00;
            error        <= 1'b0;
        end else begin
            case (state)
                CTRL_IDLE: begin
                    // Wait for a new start pulse. On a valid operation the FSM
                    // captures the selected opcode and advances to LOAD_X.                    
                    if (start) begin
                        error  <= 1'b0;
                        op_reg <= operation;
                        state  <= LOAD_X;
                    end
                end

                LOAD_X: begin
                    // Load the first operand. If the operation uses a second
                    // operand then go to LOAD_Y, otherwise enter BUSY.
                    if (load && loadX) begin
                        if (op_reg == 2'b00 || op_reg == 2'b01) begin
                            state <= LOAD_Y;
                        end else begin
                            // Square (2'b11) only needs one operand
                            state <= BUSY;
                        end
                    end
                end

                LOAD_Y: begin
                    // Load the second operand and then start execution in BUSY.
                    if (load && loadY) begin
                        state <= BUSY;
                    end
                end

                BUSY: begin
                    // Remain in BUSY until the multiplier reports completion.
                    if (operation_done) begin
                        state <= CTRL_IDLE;
                    end
                end

                default: state <= CTRL_IDLE;
            endcase
        end
    end

endmodule
