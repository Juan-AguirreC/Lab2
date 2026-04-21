/*
MODULE: MDRS_UART.sv
DESCRIPTION: Top-level integration of the MDRS math coprocessor with 
             UART communication via the mdr_driver_10bits bridge.
*/
module MDRS_UART #(
    parameter CLK_FREQ = 50000000,
    parameter BAUDRATE = 19200
)(
    input  logic clk,
    input  logic rst,
    input  logic rx,
    output logic tx,
    output logic [9:0] debug_led
);

    // ==========================================
    // Interconnect Wires
    // ==========================================
    
    // UART RX -> Driver
    logic [7:0] rx_data;
    logic       rx_flag;
    logic       parity_error;

    // Driver -> UART TX
    logic [7:0] tx_data;
    logic [7:0] tx_data0;
    logic       tx_send;
    logic       tx_ready;

    // Driver <-> MDRS
    logic [9:0] mdr_data;
    logic [1:0] mdr_op;
    logic       mdr_start;
    logic       mdr_load;
    logic [9:0] mdr_result;
    logic [9:0] mdr_remainder;
    logic       mdr_error;
    logic       mdr_ready;
    logic       mdr_loadx;
    logic       mdr_loady;

    logic [2:0] index;      // 0 a 4
    logic       active;     // indica que estamos transmitiendo
    logic       tx_valid;

    // ==========================================
    // Module Instantiations
    // ==========================================

    // 1. UART Receiver
    UART_RX #(
        .CLK_FREQ(CLK_FREQ),
        .BAUDRATE(BAUDRATE),
        .PARITY(1) // 1 = ODD Parity
    ) uart_rx_inst (
        .clk(clk),
        .rst(rst),
        .serialData(rx),
        .rxData(rx_data),
        .rxFlag(rx_flag),
        .parityError(parity_error)
    );

    // 2. UART Transmitter
    UART_TX #(
        .CLK_FREQ(CLK_FREQ),
        .BAUDRATE(BAUDRATE),
        .ODD(1),   // ODD Parity
        .EVEN(0)
    ) uart_tx_inst (
        .clk(clk),
        .rst(rst),
        .start(tx_valid),
        .data_in(tx_data),
        .tx(tx),
        .ready(tx_ready)
    );

    assign debug_led = {mdr_op, tx_data[7:0]}; // Debug LEDs show current operation and last TX data

    logic [7 : 0] last_uart_rx_data;
	logic [7 : 0] previous_uart_rx_data;

    logic [7:0] Tx_5_bytes [4:0];

    always_comb begin
        Tx_5_bytes[0] = previous_uart_rx_data;
        Tx_5_bytes[1] = last_uart_rx_data;
        Tx_5_bytes[2] = mdr_result[7:0];
        Tx_5_bytes[3] = {mdr_remainder[5:0], mdr_result[9:8]};
        Tx_5_bytes[4] = {mdr_error, mdr_ready, mdr_loady, mdr_loadx, mdr_remainder[9:6]};
    end

    logic [1:0] rx_flag_counter;
    logic delay;
    logic [2:0] counter;

    always_ff @(posedge clk or negedge rst) begin
        if (!rst) begin
            index    <= 0;
            active   <= 0;
            tx_data  <= 0;
            tx_valid <= 0;
            rx_flag_counter  <= 0;
        end else begin
            tx_valid <= 0; // default (pulso)

            if (rx_flag) begin
                rx_flag_counter <= rx_flag_counter + 1;
            end
            // detectar inicio
            if (rx_flag_counter >= 2) begin
                active <= 1;
                index  <= 0;
                rx_flag_counter <= 0;
            end

            if (delay && counter < 4) begin
                counter <= counter + 1;
            end else begin
                counter <= 0;
                delay <= 0;
            end

            if (active) begin
                if (tx_ready && !delay) begin
                    tx_data  = Tx_5_bytes[index];
                    tx_valid <= 1;
                    delay <= 1;

                    if (index == 4) begin
                        active <= 0;  // terminamos
                    end else begin
                        index <= index + 1;
                    end
                end
            end
        end
    end
        
    // 3. MDR Driver (The Bridge)
    mdr_driver_10bits #(
        .UART_TX_SWAP(0),
        .UART_RX_SWAP(0),
        .UART_RX_RECEIVED_ADD_1_SHOT(1)
    ) driver_inst (
        .clk_10MHz(clk),
        .rst(rst),
        
        // UART RX Interface
        .uart_rx_data(rx_data),
        .uart_rx_received(rx_flag),
        
        // UART TX Interface
        .uart_tx_ready(tx_ready),
        .uart_tx_data(tx_data0),
        .uart_tx_send(tx_send),
        
        // MDRS Inputs
        .mdr_data(mdr_data),
        .mdr_op(mdr_op),
        .last_uart_rx_data(last_uart_rx_data),
        .previous_uart_rx_data(previous_uart_rx_data),
        .mdr_start(mdr_start),
        .mdr_load(mdr_load),
        
        // MDRS Outputs
        .mdr_result(mdr_result),
        .mdr_reminder(mdr_remainder),
        .mdr_error(mdr_error),
        .mdr_ready(mdr_ready),
        .mdr_loadx(mdr_loadx),
        .mdr_loady(mdr_loady)
    );

    // 4. MDRS Core (The Datapath)
    MDRS #(
        .DW(10)
    ) mdrs_inst (
        .clk(clk),
        .rst(rst),
        .operation(mdr_op),
        .data(mdr_data),
        .start(mdr_start),
        .load(mdr_load),
        
        .result(mdr_result),
        .remainder(mdr_remainder),
        .loadX(mdr_loadx),
        .loadY(mdr_loady),
        .ready(mdr_ready),
        .error(mdr_error)
    );

endmodule
