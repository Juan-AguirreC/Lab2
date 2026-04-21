/*
MODULE: MDRS_if.sv
DESCRIPTION: SystemVerilog interface for MDRS.
             Groups control, data, and handshake signals between the DUT
             and the testbench. Simplifies connectivity and enables the use
             of virtual interfaces in the driver.
AUTHOR: Miguel Aguirre
*/

`timescale 1ns/1ps

interface MDRS_if #(parameter DW = 10) (input logic clk);

    logic rst;
    logic load;
    logic start;
    logic [1:0] operation;
    logic signed [DW-1:0] data;

    logic [DW-1:0] result;
    logic [DW-1:0] remainder;
    logic loadX;
    logic loadY;
    logic ready;
    logic error;

    // DUT view
    modport DUT (
        input clk, rst, load, start, operation, data,
        output result, remainder, loadX, loadY, ready, error
    );

    // TB view
    modport TB (
        output rst, load, start, operation, data,
        input result, remainder, loadX, loadY, ready, error
    );

endinterface