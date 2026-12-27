`timescale 1ns/1ps
// Basic self-checking test for axil_ecc_mem.
// Stimulus changes on falling edges; checks sample on rising edges.
module tb_axil_ecc_mem;
    import ecc_pkg::*;

    localparam int WORDS = 64;
    localparam int ADDR_W = $clog2(WORDS) + 2;
    localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;

    logic clk = 0, resetn = 0;
    always #5 clk = ~clk;

    logic              awvalid = 0, awready, wvalid = 0, wready, bvalid, bready = 0;
    logic              arvalid = 0, arready, rvalid, rready = 0;
    logic [ADDR_W-1:0] awaddr = 0, araddr = 0;
    logic [31:0]       wdata = 0, rdata;
    logic [3:0]        wstrb = 0;
    logic [1:0]        bresp, rresp;
    logic              corrected_err, uncorrectable_err;

    axil_ecc_mem #(.WORDS(WORDS)) dut (.aclk(clk), .aresetn(resetn), .*);

    int errors = 0, reads = 0, writes = 0;
    int corrected = 0, uncorrectable = 0;           // pulses seen
    int want_corrected = 0, want_uncorrectable = 0; // pulses expected

    // Reference model: the data and how many bits are flipped in each word
    logic [31:0] model [WORDS];
    int          flips [WORDS];

    task automatic check(input bit ok, input string what);
        if (!ok) begin $display("ERROR at %0t: %s", $time, what); errors++; end
    endtask

    always @(posedge clk) if (resetn) begin
        if (corrected_err)     corrected++;
        if (uncorrectable_err) uncorrectable++;
    end

    // AXI: once valid rises, valid and its payload hold until ready
    a_b_hold: assert property (@(posedge clk) disable iff (!resetn)
        bvalid && !bready |=> bvalid && $stable(bresp))
        else begin $display("ERROR: write response changed while waiting"); errors++; end
    a_r_hold: assert property (@(posedge clk) disable iff (!resetn)
        rvalid && !rready |=> rvalid && $stable({rresp, rdata}))
        else begin $display("ERROR: read response changed while waiting"); errors++; end

    // ---------------- Drivers ----------------
    task automatic send_aw(input int word, input int delay);
        repeat (delay + 1) @(negedge clk);
        awaddr  = ADDR_W'(word * 4);
        awvalid = 1;
        while (!awready) @(negedge clk);
        @(negedge clk) awvalid = 0;
    endtask

    task automatic send_w(input logic [31:0] data, input logic [3:0] strb, input int delay);
        repeat (delay + 1) @(negedge clk);
        wdata  = data;
        wstrb  = strb;
        wvalid = 1;
        while (!wready) @(negedge clk);
        @(negedge clk) wvalid = 0;
    endtask

    task automatic do_write(input int word, input logic [31:0] data, input logic [3:0] strb = 4'hF,
                            input int aw_delay = 0, input int w_delay = 0, input int b_delay = 0);
        logic [1:0] want;
        want = OKAY;
        if (strb != 4'hF) begin
            if (flips[word] == 1) want_corrected++;
            if (flips[word] == 2) begin want_uncorrectable++; want = SLVERR; end
        end
        if (want == OKAY) begin
            for (int i = 0; i < 4; i++) if (strb[i]) model[word][8*i +: 8] = data[8*i +: 8];
            flips[word] = 0;
        end
        fork
            send_aw(word, aw_delay);
            send_w(data, strb, w_delay);
        join
        while (!bvalid) @(negedge clk);
        repeat (b_delay) @(negedge clk);
        bready = 1;
        check(bresp == want, $sformatf("write %0d: bresp %b, expected %b", word, bresp, want));
        @(negedge clk) bready = 0;
        writes++;
    endtask

    task automatic do_read(input int word, input int r_delay = 0);
        logic [31:0] want;
        int n;
        n    = flips[word];
        want = model[word];
        if (n == 1) want_corrected++;
        if (n == 2) want_uncorrectable++;
        @(negedge clk);
        araddr  = ADDR_W'(word * 4);
        arvalid = 1;
        while (!arready) @(negedge clk);
        @(negedge clk) arvalid = 0;
        while (!rvalid) @(negedge clk);
        repeat (r_delay) @(negedge clk);
        rready = 1;
        check(rresp == (n == 2 ? SLVERR : OKAY), $sformatf("read %0d: rresp %b with %0d flips", word, rresp, n));
        if (n < 2) check(rdata === want, $sformatf("read %0d: got %h, expected %h", word, rdata, want));
        @(negedge clk) rready = 0;
        reads++;
    endtask

    // Flip bits directly in the memory, as a radiation upset would
    task automatic upset(input int word, input int bit_a, input int bit_b = -1);
        @(negedge clk);
        dut.mem[word][bit_a] = ~dut.mem[word][bit_a];
        flips[word]++;
        if (bit_b >= 0) begin
            dut.mem[word][bit_b] = ~dut.mem[word][bit_b];
            flips[word]++;
        end
    endtask

    // ---------------- Test ----------------
    initial begin
        int word, a, b;
        for (int i = 0; i < WORDS; i++) begin model[i] = 0; flips[i] = 0; end
        repeat (4) @(negedge clk);
        resetn = 1;

        // Every word, including the power-up value of zero
        for (int i = 0; i < WORDS; i++) do_read(i);
        for (int i = 0; i < WORDS; i++) do_write(i, $urandom);
        for (int i = 0; i < WORDS; i++) do_read(i);

        // Address first, data first, and slow masters
        do_write(1, 32'h1111_1111, 4'hF, 0, 5, 0);
        do_write(2, 32'h2222_2222, 4'hF, 5, 0, 0);
        do_write(3, 32'h3333_3333, 4'hF, 0, 0, 7);
        do_read(1); do_read(2); do_read(3, 7);

        // Every strobe pattern
        for (int s = 0; s < 16; s++) begin do_write(4, $urandom, 4'(s)); do_read(4); end

        // One flip in each of the 39 positions: read, then repair by rewriting
        for (int i = 0; i < CODE_W; i++) begin
            upset(5, i);
            do_read(5);
            do_write(5, $urandom);
        end

        // A partial write repairs a single flip
        upset(6, 10);
        do_write(6, 32'hAAAA_BBBB, 4'b0011);
        do_read(6);

        // A partial write to an uncorrectable word is refused and changes nothing
        upset(7, 3, 20);
        do_write(7, 32'hCCCC_DDDD, 4'b1000);
        do_read(7);
        do_write(7, 32'h7777_7777);     // a full write recovers the word
        do_read(7);

        // A read and a write waiting at the same time both finish
        fork
            do_write(9, 32'h9999_9999);
            do_read(8);
        join
        do_read(9);

        // Writes offered on every cycle must not lock out a waiting read
        @(negedge clk);
        awaddr = ADDR_W'(9 * 4); wdata = model[9]; wstrb = 4'hF;
        awvalid = 1; wvalid = 1; bready = 1;
        a = 0;
        fork
            begin do_read(8); a = 1; end
            begin repeat (30) @(negedge clk); check(a == 1, "read locked out by writes"); end
        join
        awvalid = 0; wvalid = 0;
        repeat (10) @(negedge clk);
        bready = 0;

        // Random mix
        for (int n = 0; n < 3000; n++) begin
            word = $urandom_range(0, WORDS - 1);
            case ($urandom_range(0, 9))
                0, 1, 2, 3: do_read(word, $urandom_range(0, 3));
                4, 5, 6: do_write(word, $urandom, 4'hF, $urandom_range(0, 3), $urandom_range(0, 3), $urandom_range(0, 3));
                7, 8: do_write(word, $urandom, 4'($urandom_range(0, 15)), $urandom_range(0, 3), $urandom_range(0, 3), $urandom_range(0, 3));
                default: if (flips[word] == 0) begin
                    a = $urandom_range(0, CODE_W - 1);
                    b = (a + $urandom_range(1, CODE_W - 1)) % CODE_W;
                    if ($urandom_range(0, 1) == 0) upset(word, a);
                    else                           upset(word, a, b);
                end
            endcase
        end

        repeat (3) @(negedge clk);
        check(corrected == want_corrected, "wrong number of corrected_err pulses");
        check(uncorrectable == want_uncorrectable, "wrong number of uncorrectable_err pulses");

        $display("Reads: %0d, writes: %0d", reads, writes);
        $display("Corrected errors: %0d, uncorrectable errors: %0d", corrected, uncorrectable);
        $display("Errors: %0d", errors);
        if (errors == 0) $display("TEST RESULT: PASS");
        else             $fatal(1, "TEST RESULT: FAIL");
        $finish;
    end

    initial begin
        #10ms;
        $fatal(1, "TEST RESULT: FAIL (timeout)");
    end
endmodule
