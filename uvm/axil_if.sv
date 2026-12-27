`timescale 1ns/1ps
`include "uvm_macros.svh"

// Bus signals, the fault-injection port of the testbench, and AXI protocol checks.
interface axil_if #(parameter int ADDR_W = 8) (input logic clk, input logic resetn);
    import uvm_pkg::*;

    logic              awvalid, awready, wvalid, wready, bvalid, bready;
    logic              arvalid, arready, rvalid, rready;
    logic [ADDR_W-1:0] awaddr, araddr;
    logic [31:0]       wdata, rdata;
    logic [3:0]        wstrb;
    logic [1:0]        bresp, rresp;
    logic              corrected_err, uncorrectable_err;

    // Flips the marked bits of one stored word
    logic              upset_en;
    logic [ADDR_W-3:0] upset_index;
    logic [38:0]       upset_mask;

    // Once valid rises, valid and its payload must hold until ready.
    a_aw: assert property (@(posedge clk) disable iff (!resetn)
        awvalid && !awready |=> awvalid && $stable(awaddr))
        else `uvm_error("AXI", "AW changed before it was accepted")
    a_w: assert property (@(posedge clk) disable iff (!resetn)
        wvalid && !wready |=> wvalid && $stable({wdata, wstrb}))
        else `uvm_error("AXI", "W changed before it was accepted")
    a_b: assert property (@(posedge clk) disable iff (!resetn)
        bvalid && !bready |=> bvalid && $stable(bresp))
        else `uvm_error("AXI", "B changed before it was accepted")
    a_ar: assert property (@(posedge clk) disable iff (!resetn)
        arvalid && !arready |=> arvalid && $stable(araddr))
        else `uvm_error("AXI", "AR changed before it was accepted")
    a_r: assert property (@(posedge clk) disable iff (!resetn)
        rvalid && !rready |=> rvalid && $stable({rresp, rdata}))
        else `uvm_error("AXI", "R changed before it was accepted")
endinterface
