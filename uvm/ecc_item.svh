typedef enum {READ, WRITE, READ_WRITE, UPSET} kind_e;
typedef enum {TOGETHER, ADDR_FIRST, DATA_FIRST} order_e;

// One bus operation, or one upset (bits flipped in a stored word).
class ecc_item extends uvm_sequence_item;
    rand kind_e       kind;
    rand bit [5:0]    index;            // word number
    rand bit [5:0]    read_index;       // READ_WRITE only: the word to read
    rand bit [31:0]   data;
    rand bit [3:0]    strb;

    rand bit [5:0]    bit_a, bit_b;     // UPSET only: positions to flip
    rand bit          two_bits;
    bit [38:0]        mask;

    rand int unsigned addr_delay, data_delay, ready_delay;
    rand bit          early_ready;      // ready before valid

    // Set by the monitor
    bit [1:0]         resp;
    int               corrected, uncorrectable;     // pulses seen
    order_e           order;

    // Set by the scoreboard
    int               flips;            // bits flipped when the word was accessed
    bit [5:0]         flip_pos;         // position, when one bit was flipped

    constraint c_bits  { bit_a < 39; bit_b < 39; bit_a != bit_b; }
    constraint c_delay { addr_delay < 4; data_delay < 4; ready_delay < 4; }

    `uvm_object_utils(ecc_item)

    function new(string name = "ecc_item");
        super.new(name);
    endfunction

    function void post_randomize();
        mask = '0;
        mask[bit_a] = 1'b1;
        if (two_bits) mask[bit_b] = 1'b1;
    endfunction

    function string convert2string();
        if (kind == UPSET) return $sformatf("UPSET word %0d mask %h", index, mask);
        return $sformatf("%s word %0d data %h strb %b resp %b corrected %0d uncorrectable %0d",
                         kind.name(), index, data, strb, resp, corrected, uncorrectable);
    endfunction
endclass
