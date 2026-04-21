/*
MODULE: MDRS_driver.sv
DESCRIPTION: Testbench driver class for MDRS.
             Generates stimulus for all supported operations (multiply,
             divide, sqrt, square) using the interface signals. Handles
             reset, control pulses, operand loading, and waits for
             operation completion.
AUTHOR: Miguel Aguirre
*/

`timescale 1ns/1ps

`include "MDRS_if.sv"

class MDRS_driver #(parameter DW = 10);

    virtual MDRS_if #(DW) vif;

    function new(virtual MDRS_if #(DW) vif);
        this.vif = vif;
    endfunction

    task reset();
        vif.rst = 0;
        vif.load = 0;
        vif.start = 0;
        vif.operation = 0;
        vif.data = 0;

        #1;
        @(posedge vif.clk);
        vif.rst = 1;
    endtask

    task pulse_start(logic [1:0] op);
        @(posedge vif.clk);
        vif.start = 1;
        vif.operation = op;
        @(posedge vif.clk);
        vif.start = 0;
    endtask

    task pulse_load(logic signed [DW-1:0] value);
        @(posedge vif.clk);
        vif.data = value;
        vif.load = 1;
        @(posedge vif.clk);
        vif.load = 0;
    endtask

    task wait_done();
        wait (vif.ready == 0);
        wait (vif.ready == 1);
    endtask

    task wait_loadX();
        wait (vif.loadX == 1);
    endtask

    task wait_loadY();
        wait (vif.loadY == 1);
    endtask

    task multiply(logic signed [DW-1:0] a, logic signed [DW-1:0] b);
        pulse_start(2'b00);

        wait_loadX();
        pulse_load(a);

        wait_loadY();
        pulse_load(b);

        wait_done();
    endtask

    task divide(logic signed [DW-1:0] a, logic signed [DW-1:0] b);
        pulse_start(2'b01);

        wait_loadX();
        pulse_load(a);

        wait_loadY();
        pulse_load(b);

        wait_done();
    endtask

    task square(logic signed [DW-1:0] a);
        pulse_start(2'b11);

        wait_loadX();
        pulse_load(a);

        wait_done();
    endtask

    task sqrt(logic signed [DW-1:0] a);
        pulse_start(2'b10);

        wait_loadX();
        pulse_load(a);

        wait_done();
    endtask

endclass