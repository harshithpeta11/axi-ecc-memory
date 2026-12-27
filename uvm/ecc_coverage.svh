// Records which situations the test has reached.
class ecc_coverage extends uvm_subscriber #(ecc_item);
    `uvm_component_utils(ecc_coverage)
    typedef enum {RD, WR_FULL, WR_PARTIAL} access_e;
    access_e access;
    ecc_item t;

    covergroup cg;
        option.per_instance = 1;

        cp_access: coverpoint access { bins kind[] = {RD, WR_FULL, WR_PARTIAL}; }
        cp_flips:  coverpoint t.flips { bins none = {0}; bins one = {1}; bins two = {2}; }
        cx_access_flips: cross cp_access, cp_flips;

        // Each of the 39 positions, corrected by a read and by a partial write
        cp_read_pos:  coverpoint t.flip_pos iff (access == RD && t.flips == 1)
                      { bins pos[] = {[0:38]}; }
        cp_write_pos: coverpoint t.flip_pos iff (access == WR_PARTIAL && t.flips == 1)
                      { bins pos[] = {[0:38]}; }

        cp_strb:  coverpoint t.strb iff (access != RD) { bins value[] = {[0:15]}; }
        cp_order: coverpoint t.order iff (access != RD)
                  { bins value[] = {TOGETHER, ADDR_FIRST, DATA_FIRST}; }
        cp_index: coverpoint t.index { bins first = {0}; bins last = {63}; bins middle = {[1:62]}; }
    endgroup

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg = new();
    endfunction

    function void write(ecc_item t);
        this.t = t;
        access = (t.kind == READ) ? RD : (t.strb == 4'hF) ? WR_FULL : WR_PARTIAL;
        cg.sample();
    endfunction

    function void report_phase(uvm_phase phase);
        real pct;
        pct = cg.get_inst_coverage();
        `uvm_info("COV", $sformatf("functional coverage %0.1f%%", pct), UVM_LOW)
        if (pct < 100.0) `uvm_error("COV", "coverage goal of 100% not reached")
    endfunction
endclass
