`timescale 1ns/1ps
// AXI4-Lite memory protected by ECC. One transaction is processed at a time.
//
// - A read with one flipped bit returns corrected data and OKAY.
// - A read with two flipped bits returns SLVERR.
// - A full-word write stores a new codeword.
// - A partial write (some strobes low) reads, corrects, merges and writes back.
//   If the old word is uncorrectable it returns SLVERR and leaves it unchanged,
//   so bad data is never given a fresh, valid code.
module axil_ecc_mem
    import ecc_pkg::*;
#(
    parameter int WORDS  = 1024,                    // power of two
    parameter int ADDR_W = $clog2(WORDS) + 2        // byte address
) (
    input  logic              aclk,
    input  logic              aresetn,              // synchronous

    input  logic              awvalid,
    output logic              awready,
    input  logic [ADDR_W-1:0] awaddr,

    input  logic              wvalid,
    output logic              wready,
    input  logic [31:0]       wdata,
    input  logic [3:0]        wstrb,

    output logic              bvalid,
    input  logic              bready,
    output logic [1:0]        bresp,

    input  logic              arvalid,
    output logic              arready,
    input  logic [ADDR_W-1:0] araddr,

    output logic              rvalid,
    input  logic              rready,
    output logic [31:0]       rdata,
    output logic [1:0]        rresp,

    // One-cycle pulses, one for each word found with an error
    output logic              corrected_err,
    output logic              uncorrectable_err
);
    localparam logic [1:0] OKAY = 2'b00, SLVERR = 2'b10;
    localparam int INDEX_W = ADDR_W - 2;

    typedef enum logic [2:0] {IDLE, CHECK, MERGE, WRITE_RESP, READ_RESP} state_t;
    state_t state;

    // ---------------- Request registers ----------------
    // Address and write data can arrive in either order.
    logic               aw_held, w_held, ar_held;
    logic [INDEX_W-1:0] aw_index, ar_index;
    logic [31:0]        w_data;
    logic [3:0]         w_strb;

    assign awready = !aw_held;
    assign wready  = !w_held;
    assign arready = !ar_held;

    logic write_done, read_done;
    assign write_done = bvalid && bready;
    assign read_done  = rvalid && rready;

    always_ff @(posedge aclk)
        if (!aresetn) begin
            aw_held <= 1'b0;
            w_held  <= 1'b0;
            ar_held <= 1'b0;
        end else begin
            if (awvalid && awready) begin aw_held <= 1'b1; aw_index <= awaddr[ADDR_W-1:2]; end
            if (wvalid  && wready)  begin w_held  <= 1'b1; w_data <= wdata; w_strb <= wstrb; end
            if (arvalid && arready) begin ar_held <= 1'b1; ar_index <= araddr[ADDR_W-1:2]; end
            if (write_done) begin aw_held <= 1'b0; w_held <= 1'b0; end
            if (read_done)  ar_held <= 1'b0;
        end

    // ---------------- Arbitration ----------------
    // Writes go first. A waiting read is not starved: after each write there is
    // one IDLE cycle before another write can be held, and the read starts then.
    logic start_write, start_read, doing_write;
    assign start_write = state == IDLE && aw_held && w_held;
    assign start_read  = state == IDLE && ar_held && !start_write;

    // ---------------- Memory ----------------
    logic [CODE_W-1:0]  mem [WORDS];
    logic [CODE_W-1:0]  mem_out;
    logic [INDEX_W-1:0] mem_index;
    logic               mem_write;
    logic [31:0]        mem_wdata, merged;

    initial for (int i = 0; i < WORDS; i++) mem[i] = '0;   // zero is a valid codeword

    assign mem_index = (start_read || (state != IDLE && !doing_write)) ? ar_index : aw_index;
    assign mem_write = aresetn && ((start_write && w_strb == 4'hF) || state == MERGE);
    assign mem_wdata = (state == MERGE) ? merged : w_data;

    // Plain always, so that a testbench can also flip stored bits.
    always @(posedge aclk) begin
        if (mem_write) mem[mem_index] <= encode(mem_wdata);
        mem_out <= mem[mem_index];
    end

    decoded_t   dec;
    logic [31:0] old_data;
    assign dec = decode(mem_out);

    always_comb
        for (int i = 0; i < 4; i++)
            merged[8*i +: 8] = w_strb[i] ? w_data[8*i +: 8] : old_data[8*i +: 8];

    // ---------------- Control ----------------
    assign bvalid = state == WRITE_RESP;
    assign rvalid = state == READ_RESP;
    assign rdata  = old_data;

    always_ff @(posedge aclk)
        if (!aresetn) begin
            state             <= IDLE;
            doing_write       <= 1'b0;
            corrected_err     <= 1'b0;
            uncorrectable_err <= 1'b0;
            bresp             <= OKAY;
            rresp             <= OKAY;
            old_data          <= '0;
        end else begin
            corrected_err     <= 1'b0;
            uncorrectable_err <= 1'b0;

            case (state)
                IDLE:
                    if (start_write) begin
                        doing_write <= 1'b1;
                        bresp       <= OKAY;
                        state       <= (w_strb == 4'hF) ? WRITE_RESP : CHECK;
                    end else if (start_read) begin
                        doing_write <= 1'b0;
                        state       <= CHECK;
                    end

                CHECK: begin
                    old_data          <= dec.data;
                    corrected_err     <= dec.corrected;
                    uncorrectable_err <= dec.uncorrectable;
                    if (doing_write) begin
                        bresp <= dec.uncorrectable ? SLVERR : OKAY;
                        state <= dec.uncorrectable ? WRITE_RESP : MERGE;
                    end else begin
                        rresp <= dec.uncorrectable ? SLVERR : OKAY;
                        state <= READ_RESP;
                    end
                end

                MERGE:      state <= WRITE_RESP;
                WRITE_RESP: if (bready) state <= IDLE;
                READ_RESP:  if (rready) state <= IDLE;
                default:    state <= IDLE;
            endcase
        end
endmodule
