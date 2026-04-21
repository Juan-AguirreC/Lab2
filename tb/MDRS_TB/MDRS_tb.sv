/*
MODULE: MDRS_tb
DESCRIPTION:
    Top-level UVM testbench for the MDRS block.
    Instantiates the DUT, the interface and launches the UVM test.
AUTHOR: Miguel Aguirre
*/
`timescale 1ns/1ps

import uvm_pkg::*;
import MDRS_uvm_pkg::*;
`include "uvm_macros.svh"
`include "MDRS_if.sv"

module MDRS_tb;

    parameter DW = 10;

    // --------------------------------------------------
    // Clock – spec: 5 MHz -> 200 ns period, 100 ns half-period
    // --------------------------------------------------
    logic clk = 0;
    always #100 clk = ~clk;

    // --------------------------------------------------
    // Interface instance
    // --------------------------------------------------
    MDRS_if #(DW) intf (.clk(clk));

    // --------------------------------------------------
    // Reset – forzado en alto (activo) desde el tiempo 0
    // para que el DUT arranque en estado conocido antes
    // de que el driver UVM tome el control y lo libere.
    // --------------------------------------------------
    initial begin
        intf.rst = 0;
    end

    // --------------------------------------------------
    // DUT instance
    // --------------------------------------------------
    MDRS #(.DW(DW)) dut (
        .clk       (clk),
        .rst       (intf.rst),
        .operation (intf.operation),
        .data      (intf.data),
        .result    (intf.result),
        .remainder (intf.remainder),
        .start     (intf.start),
        .load      (intf.load),
        .loadX     (intf.loadX),
        .loadY     (intf.loadY),
        .ready     (intf.ready),
        .error     (intf.error)
    );

    // --------------------------------------------------
    // UVM startup
    // --------------------------------------------------
    initial begin
        uvm_config_db #(virtual MDRS_if #(DW))::set(null, "*", "vif", intf);
        run_test("MDRS_test");
    end

endmodule : MDRS_tb