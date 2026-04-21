/*
MODULE: MDRS_UART_tb.sv
DESCRIPTION: Testbench for the MDR_Top module. Simulates the Python 
             UART driver script by generating bit-banged 19200 baud 
             serial commands with ODD parity to control the MDRS math core.
AUTHOR:
*/

`timescale 1ns / 1ps

module MDRS_UART_tb;

    // Same frequencies as your default MDR_Top implementation
    parameter CLK_FREQ = 10000000;
    parameter BAUDRATE = 19200;
    
    // Bit period for 19200 baud in nanoseconds (approx 52083.33 ns)
    localparam real BIT_PERIOD_NS = 1000000000.0 / BAUDRATE;

    logic clk;
    logic rst;
    logic rx;
    logic tx;
    logic [9:0] debug_led;


    // Instantiate the Top-Level DUT
    MDRS_UART #(
        .CLK_FREQ(CLK_FREQ),
        .BAUDRATE(BAUDRATE)
    ) dut (
        .clk(clk),
        .rst(rst),
        .rx(rx),
        .tx(tx),
        .debug_led(debug_led)
    );

    // Clock generation (10 MHz)
    initial begin
        clk = 0;
        forever #50 clk = ~clk; // 100ns period
    end

    // Task to bit-bang a single UART byte with ODD parity
    task send_uart_byte(input logic [7:0] data_byte);
        integer i;
        logic parity;
        begin
            // Calculate ODD parity (XNOR of all data bits)
            parity = ~(^data_byte);

            // Start bit (0)
            rx = 0;
            #(BIT_PERIOD_NS);

            // Data bits (LSB first)
            for (i = 0; i < 8; i++) begin
                rx = data_byte[i];
                #(BIT_PERIOD_NS);
            end

            // Parity bit
            rx = parity;
            #(BIT_PERIOD_NS);

            // Stop bits (2 bits duration for safety)
            rx = 1;
            #(BIT_PERIOD_NS * 2);
        end
    endtask

    // Helper task to format and send the 2-byte command frames
    task send_command(input logic [1:0] op, input logic load_cmd, input logic start_cmd, input logic [9:0] data);
        logic [7:0] tx0, tx1;
        begin
            // Format based on mdr_driver_10bits specifications
            tx0 = {data[2:0], op, load_cmd, start_cmd, 1'b1}; // Trigger = 1
            tx1 = {data[9:3], 1'b0};
            
            send_uart_byte(tx0);
            send_uart_byte(tx1);
        end
    endtask

    task start_op(input logic [1:0] op);
        send_command(op, 1'b0, 1'b1, 10'd0);
    endtask

    task load_data(input logic signed [9:0] data);
        send_command(2'b00, 1'b1, 1'b0, data);
    endtask

    // Task to send a clear command (Trigger=1, Start=0, Load=0, Data=0)
    // This is required to reset the 1-shot edge detectors in the MDR driver
    task send_clear();
        begin
            send_uart_byte(8'h01);
            send_uart_byte(8'h00);
        end
    endtask

    // Task to actively wait exactly the time required for the DUT 
    // to send its 5-byte UART response (5 bytes * 12 bits = 60 bit periods)
    task wait_response();
        begin
            #(BIT_PERIOD_NS * (6 * 12 + 5)); // 60 bits + 5 bits of safety margin
        end
    endtask

    // Test sequence
    initial begin
        // Initialize
        rst = 0;
        rx  = 1; // Idle high

        #200;
        rst = 1;
        #200;


// --- Test 4: Square 7^2 ---
        $display("[%0t] INFO: Sending START command for SQUARE", $time);
        start_op(2'b11); // OP_SQUARE
        wait_response();
        send_clear();
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand X (7)", $time);
        load_data(-10'd7); // SQUARE only takes one operand
        wait_response();         // Wait for calculation and 5-byte UART result payload
        send_clear();

        wait_response();

        $stop;
        
        // --- Test 1: Multiplication 5 * -6 ---
        $display("[%0t] INFO: Sending START command for MULT", $time);
        start_op(2'b00); // OP_MULT
        wait_response();        // Wait for command processing and UART echo
        send_clear();    // Reset the 1-shot registers
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand X (5)", $time);
        load_data(10'd5);
        wait_response();
        send_clear();    // Reset the 1-shot registers
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand Y (-6)", $time);
        load_data(-10'd6);
        wait_response();        // Wait ample time for calculation and the 5-byte UART result payload
        send_clear();    // Reset the 1-shot registers
        
        wait_response();

        // --- Test 2: Division 20 / 3 ---
        $display("[%0t] INFO: Sending START command for DIV", $time);
        start_op(2'b01); // OP_DIV
        wait_response();
        send_clear();
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand X (20)", $time);
        load_data(10'd20);
        wait_response();
        send_clear();
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand Y (3)", $time);
        load_data(10'd3);
        wait_response();        // Wait for calculation and 5-byte UART result payload
        send_clear();
        
        wait_response();

        // --- Test 3: Square Root sqrt(20) ---
        $display("[%0t] INFO: Sending START command for SQRT", $time);
        start_op(2'b10); // OP_SQRT
        wait_response();
        send_clear();
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand X (20)", $time);
        load_data(10'd20); // SQRT only takes one operand
        wait_response();          // Wait for calculation and 5-byte UART result payload
        send_clear();
        
        wait_response();

        // --- Test 4: Square 7^2 ---
        $display("[%0t] INFO: Sending START command for SQUARE", $time);
        start_op(2'b11); // OP_SQUARE
        wait_response();
        send_clear();
        wait_response();
        
        $display("[%0t] INFO: Sending LOAD command for Operand X (7)", $time);
        load_data(10'd7); // SQUARE only takes one operand
        wait_response();         // Wait for calculation and 5-byte UART result payload
        send_clear();

        $display("[%0t] INFO: Test sequence completed", $time);
        $stop;
    end

endmodule