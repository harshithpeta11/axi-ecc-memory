// Watches the bus and reports each completed read, write and upset.
// It uses only the signals, never the driver's items.
class ecc_monitor extends uvm_monitor;
    `uvm_component_utils(ecc_monitor)
    virtual axil_if vif;
    uvm_analysis_port #(ecc_item) ap;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        ap = new("ap", this);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "vif", vif))
            `uvm_fatal("MON", "no virtual interface")
    endfunction

    task run_phase(uvm_phase phase);
        bit [5:0]  aw_index, ar_index;
        bit [31:0] w_data;
        bit [3:0]  w_strb;
        int        cycle, aw_cycle, w_cycle;
        int        corrected, uncorrectable;    // pulses since the last response
        ecc_item   t;

        forever begin
            @(posedge vif.clk);
            if (!vif.resetn) continue;
            cycle++;
            if (vif.corrected_err)     corrected++;
            if (vif.uncorrectable_err) uncorrectable++;

            if (vif.awvalid && vif.awready) begin aw_index = vif.awaddr[7:2]; aw_cycle = cycle; end
            if (vif.wvalid && vif.wready) begin w_data = vif.wdata; w_strb = vif.wstrb; w_cycle = cycle; end
            if (vif.arvalid && vif.arready) ar_index = vif.araddr[7:2];

            if (vif.upset_en) begin
                t = ecc_item::type_id::create("t");
                t.kind  = UPSET;
                t.index = vif.upset_index;
                t.mask  = vif.upset_mask;
                ap.write(t);
            end

            if ((vif.bvalid && vif.bready) || (vif.rvalid && vif.rready)) begin
                t = ecc_item::type_id::create("t");
                if (vif.bvalid) begin
                    t.kind  = WRITE;
                    t.index = aw_index;
                    t.data  = w_data;
                    t.strb  = w_strb;
                    t.resp  = vif.bresp;
                    t.order = (aw_cycle == w_cycle) ? TOGETHER : (aw_cycle < w_cycle) ? ADDR_FIRST : DATA_FIRST;
                end else begin
                    t.kind  = READ;
                    t.index = ar_index;
                    t.data  = vif.rdata;
                    t.resp  = vif.rresp;
                end
                t.corrected     = corrected;
                t.uncorrectable = uncorrectable;
                corrected       = 0;
                uncorrectable   = 0;
                ap.write(t);
            end
        end
    endtask
endclass
