// Turns items into bus activity. Signals change on falling clock edges.
class ecc_driver extends uvm_driver #(ecc_item);
    `uvm_component_utils(ecc_driver)
    virtual axil_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db#(virtual axil_if)::get(this, "", "vif", vif))
            `uvm_fatal("DRV", "no virtual interface")
    endfunction

    task run_phase(uvm_phase phase);
        vif.awvalid = 0; vif.wvalid = 0; vif.bready = 0;
        vif.arvalid = 0; vif.rready = 0; vif.upset_en = 0;
        wait (vif.resetn);
        @(negedge vif.clk);
        forever begin
            seq_item_port.get_next_item(req);
            case (req.kind)
                READ:  read(req.index);
                WRITE: write();
                READ_WRITE: fork
                    read(req.read_index);
                    write();
                join
                UPSET: upset();
            endcase
            seq_item_port.item_done();
        end
    endtask

    task write();
        fork
            begin
                repeat (req.addr_delay) @(negedge vif.clk);
                vif.awaddr  = {req.index, 2'b00};
                vif.awvalid = 1;
                while (!vif.awready) @(negedge vif.clk);
                @(negedge vif.clk);
                vif.awvalid = 0;
            end
            begin
                repeat (req.data_delay) @(negedge vif.clk);
                vif.wdata  = req.data;
                vif.wstrb  = req.strb;
                vif.wvalid = 1;
                while (!vif.wready) @(negedge vif.clk);
                @(negedge vif.clk);
                vif.wvalid = 0;
            end
        join
        if (req.early_ready) vif.bready = 1;
        while (!vif.bvalid) @(negedge vif.clk);
        if (!req.early_ready) begin
            repeat (req.ready_delay) @(negedge vif.clk);
            vif.bready = 1;
        end
        @(negedge vif.clk);
        vif.bready = 0;
    endtask

    task read(bit [5:0] index);
        repeat (req.addr_delay) @(negedge vif.clk);
        vif.araddr  = {index, 2'b00};
        vif.arvalid = 1;
        while (!vif.arready) @(negedge vif.clk);
        @(negedge vif.clk);
        vif.arvalid = 0;
        if (req.early_ready) vif.rready = 1;
        while (!vif.rvalid) @(negedge vif.clk);
        if (!req.early_ready) begin
            repeat (req.ready_delay) @(negedge vif.clk);
            vif.rready = 1;
        end
        @(negedge vif.clk);
        vif.rready = 0;
    endtask

    task upset();
        vif.upset_index = req.index;
        vif.upset_mask  = req.mask;
        vif.upset_en    = 1;
        @(negedge vif.clk);
        vif.upset_en    = 0;
    endtask
endclass
