// Predicts every response from a simple model: the data each word should hold
// and which of its 39 stored bits are flipped. It does not use the ECC code.
class ecc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ecc_scoreboard)
    uvm_analysis_imp  #(ecc_item, ecc_scoreboard) imp;
    uvm_analysis_port #(ecc_item) checked_ap;       // to coverage

    bit [31:0] data [64];
    bit [38:0] flipped [64];
    int reads, writes, full_writes, upsets, corrected, uncorrectable;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        imp        = new("imp", this);
        checked_ap = new("checked_ap", this);
    endfunction

    function void write(ecc_item t);
        bit bad, looks_at_old_word;

        if (t.kind == UPSET) begin
            flipped[t.index] ^= t.mask;
            if ($countones(flipped[t.index]) > 2)
                `uvm_fatal("SCB", "stimulus error: more than two flips in one word")
            upsets++;
            return;
        end

        t.flips = $countones(flipped[t.index]);
        for (int i = 0; i < 39; i++) if (flipped[t.index][i]) t.flip_pos = 6'(i);
        looks_at_old_word = t.kind == READ || t.strb != 4'hF;
        bad = looks_at_old_word && t.flips == 2;

        verify(t, t.resp == (bad ? 2'b10 : 2'b00), "wrong response");
        verify(t, t.corrected == int'(looks_at_old_word && t.flips == 1), "wrong corrected_err");
        verify(t, t.uncorrectable == int'(bad), "wrong uncorrectable_err");

        if (t.kind == READ) begin
            reads++;
            if (!bad) verify(t, t.data == data[t.index],
                            $sformatf("wrong data, expected %h", data[t.index]));
        end else begin
            writes++;
            if (t.strb == 4'hF) full_writes++;
            if (!bad) begin
                for (int i = 0; i < 4; i++)
                    if (t.strb[i]) data[t.index][8*i +: 8] = t.data[8*i +: 8];
                flipped[t.index] = '0;
            end
        end
        corrected     += t.corrected;
        uncorrectable += t.uncorrectable;
        checked_ap.write(t);
    endfunction

    function void verify(ecc_item t, bit ok, string what);
        if (!ok) `uvm_error("SCB", {what, ": ", t.convert2string(), $sformatf(" (%0d flips)", t.flips)})
    endfunction

    function void report_phase(uvm_phase phase);
        `uvm_info("SCB", $sformatf("%0d reads, %0d writes (%0d full), %0d upsets, %0d corrected, %0d uncorrectable",
                                   reads, writes, full_writes, upsets, corrected, uncorrectable), UVM_LOW)
        if (reads == 0 || writes == 0) `uvm_error("SCB", "nothing was checked")
    endfunction
endclass
