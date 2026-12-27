`timescale 1ns/1ps
// Checks the code alone: every single flip and every pair of flips.
module tb_ecc;
    import ecc_pkg::*;

    int checks = 0, errors = 0;

    task automatic check(input logic [31:0] data, input logic [CODE_W-1:0] flips);
        decoded_t r;
        int n;
        n = $countones(flips);
        r = decode(encode(data) ^ flips);
        checks++;
        if (r.corrected != (n == 1) || r.uncorrectable != (n == 2) ||
            (n < 2 && r.data !== data)) begin
            $display("ERROR: data %h flips %h -> %h corrected=%b uncorrectable=%b",
                     data, flips, r.data, r.corrected, r.uncorrectable);
            errors++;
        end
    endtask

    initial begin
        logic [31:0] data;
        logic [CODE_W-1:0] one;
        one = 1;
        for (int n = 0; n < 100; n++) begin
            data = (n == 0) ? 32'h0 : (n == 1) ? 32'hFFFF_FFFF : $urandom;
            check(data, '0);
            for (int i = 0; i < CODE_W; i++) begin
                check(data, one << i);
                for (int j = i + 1; j < CODE_W; j++)
                    check(data, (one << i) | (one << j));
            end
        end
        $display("Checks: %0d, errors: %0d", checks, errors);
        if (errors == 0) $display("TEST RESULT: PASS");
        else             $fatal(1, "TEST RESULT: FAIL");
        $finish;
    end
endmodule
