class ecc_base_seq extends uvm_sequence #(ecc_item);
    `uvm_object_utils(ecc_base_seq)

    function new(string name = "ecc_base_seq");
        super.new(name);
    endfunction

    task read(int word);
        req = ecc_item::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { kind == READ; index == word; })
            `uvm_fatal("SEQ", "randomize failed")
        finish_item(req);
    endtask

    task write(int word, bit partial);
        req = ecc_item::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { kind == WRITE; index == word;
                                    (strb != 4'hF) == partial; })
            `uvm_fatal("SEQ", "randomize failed")
        finish_item(req);
    endtask

    task flip(int word, int position);
        req = ecc_item::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { kind == UPSET; index == word;
                                    bit_a == position; two_bits == 0; })
            `uvm_fatal("SEQ", "randomize failed")
        finish_item(req);
    endtask
endclass

// Every bit position, corrected by a read and by a partial write.
class single_flip_seq extends ecc_base_seq;
    `uvm_object_utils(single_flip_seq)

    function new(string name = "single_flip_seq");
        super.new(name);
    endfunction

    task body();
        for (int pos = 0; pos < 39; pos++) begin
            int word;
            word = $urandom_range(0, 63);
            write(word, 0);
            flip(word, pos);
            read(word);         // corrected, but the stored bit stays flipped
            write(word, 1);     // corrected and repaired
            read(word);
        end
    endtask
endclass

// Two separate upsets in one word: refused until a full write replaces it.
class double_flip_seq extends ecc_base_seq;
    `uvm_object_utils(double_flip_seq)

    function new(string name = "double_flip_seq");
        super.new(name);
    endfunction

    task body();
        repeat (100) begin
            int word, a, b;
            word = $urandom_range(0, 63);
            a    = $urandom_range(0, 38);
            b    = (a + $urandom_range(1, 38)) % 39;
            write(word, 0);
            flip(word, a);
            flip(word, b);
            read(word);         // SLVERR
            write(word, 1);     // SLVERR, word unchanged
            read(word);         // still SLVERR
            write(word, 0);     // recovers the word
            read(word);
        end
    endtask
endclass

// Random mix of everything, including reads and writes at the same time.
class random_seq extends ecc_base_seq;
    `uvm_object_utils(random_seq)

    function new(string name = "random_seq");
        super.new(name);
    endfunction

    task body();
        bit upset_word [64];    // words not fully rewritten since their upset
        bit full;
        repeat (5000) begin
            req = ecc_item::type_id::create("req");
            // Half the writes cover the full word. Only those repair a double flip,
            // so if they are rare the test is spent on refused accesses.
            full = 1'($urandom_range(0, 1));
            if (!req.randomize() with { (strb == 4'hF) == full; })
                `uvm_fatal("SEQ", "randomize failed")
            // At most one upset per word, so no word has more than two flips
            if (req.kind == UPSET) begin
                if (upset_word[req.index]) continue;
                upset_word[req.index] = 1;
            end else if (req.kind != READ && req.strb == 4'hF)
                upset_word[req.index] = 0;
            start_item(req);
            finish_item(req);
        end
        for (int i = 0; i < 64; i++) read(i);
    endtask
endclass
