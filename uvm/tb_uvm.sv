`timescale 1ns/1ps
module tb_uvm;
    import uvm_pkg::*;
    import ecc_uvm_pkg::*;

    logic clk = 0, resetn = 0;
    always #5 clk = ~clk;

    axil_if bus (.clk(clk), .resetn(resetn));

    axil_ecc_mem #(.WORDS(64)) dut (
        .aclk(clk), .aresetn(resetn),
        .awvalid(bus.awvalid), .awready(bus.awready), .awaddr(bus.awaddr),
        .wvalid(bus.wvalid), .wready(bus.wready), .wdata(bus.wdata), .wstrb(bus.wstrb),
        .bvalid(bus.bvalid), .bready(bus.bready), .bresp(bus.bresp),
        .arvalid(bus.arvalid), .arready(bus.arready), .araddr(bus.araddr),
        .rvalid(bus.rvalid), .rready(bus.rready), .rdata(bus.rdata), .rresp(bus.rresp),
        .corrected_err(bus.corrected_err), .uncorrectable_err(bus.uncorrectable_err)
    );

    // Upsets change the stored bits directly, as radiation would.
    always @(posedge clk)
        if (bus.upset_en) dut.mem[bus.upset_index] <= dut.mem[bus.upset_index] ^ bus.upset_mask;

    initial begin
        repeat (4) @(negedge clk);
        resetn = 1;
    end

    initial begin
        uvm_config_db#(virtual axil_if)::set(null, "*", "vif", bus);
        uvm_root::get().set_timeout(10ms);     // a hung bus must fail, not run forever
        run_test("ecc_test");
    end
endmodule
