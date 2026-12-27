`timescale 1ns/1ps
// Extended Hamming code for 32 data bits: corrects one flipped bit, detects two.
//
// Codeword bit:  0            overall parity
//                1,2,4,8,16,32  check bits
//                the other 32   data bits, in order
//
// The check bits make the XOR of the positions of all 1 bits equal to zero.
// If one bit flips, that XOR (the syndrome) becomes the position of the flip.
package ecc_pkg;
    localparam int DATA_W = 32;
    localparam int CODE_W = 39;

    typedef struct packed {
        logic [DATA_W-1:0] data;
        logic              corrected;       // one flip, fixed
        logic              uncorrectable;   // data cannot be trusted
    } decoded_t;

    function automatic logic is_check(input int pos);
        return (pos & (pos - 1)) == 0;      // 0 and the powers of two
    endfunction

    function automatic logic [5:0] syndrome(input logic [CODE_W-1:0] code);
        logic [5:0] syn;
        syn = '0;
        for (int i = 1; i < CODE_W; i++)
            if (code[i]) syn = syn ^ 6'(i);
        return syn;
    endfunction

    function automatic logic [CODE_W-1:0] encode(input logic [DATA_W-1:0] data);
        logic [CODE_W-1:0] code;
        logic [5:0] syn;
        int d;
        code = '0;
        d = 0;
        for (int i = 1; i < CODE_W; i++)
            if (!is_check(i)) begin
                code[i] = data[d];
                d++;
            end
        syn = syndrome(code);
        for (int i = 0; i < 6; i++) code[1 << i] = syn[i];
        code[0] = ^code[CODE_W-1:1];
        return code;
    endfunction

    function automatic decoded_t decode(input logic [CODE_W-1:0] code);
        decoded_t r;
        logic [CODE_W-1:0] fixed;
        logic [5:0] syn;
        logic odd;
        int d;
        syn   = syndrome(code);
        odd   = ^code;                      // 1 when an odd number of bits flipped
        fixed = code;
        for (int i = 0; i < CODE_W; i++)
            if (odd && syn == 6'(i)) fixed[i] = ~code[i];

        r = '0;
        d = 0;
        for (int i = 1; i < CODE_W; i++)
            if (!is_check(i)) begin
                r.data[d] = fixed[i];
                d++;
            end
        r.corrected     = odd && (syn < 6'(CODE_W));
        r.uncorrectable = odd ? (syn >= 6'(CODE_W)) : (syn != 0);
        return r;
    endfunction
endpackage
