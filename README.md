# AXI4-Lite memory with error correction

A SystemVerilog memory that corrects any single flipped bit in a word and detects any two. Each 32-bit word is stored with 7 check bits, using an extended Hamming code.

## Behaviour

| Access | No flips | One flip | Two flips |
|---|---|---|---|
| Read | data, OKAY | corrected data, OKAY | SLVERR |
| Full-word write | stored, OKAY | stored, OKAY | stored, OKAY |
| Partial write | merged, OKAY | corrected, merged, OKAY | SLVERR, word unchanged |

A partial write reads the old word first, because the check bits cover the whole word. If the old word cannot be corrected, the write is refused. Storing it would give bad data a valid code.

`corrected_err` and `uncorrectable_err` pulse for one cycle when a read or partial write finds an error.

## Files

- `rtl/ecc_pkg.sv`: encode and decode functions
- `rtl/axil_ecc_mem.sv`: AXI4-Lite interface, control and memory
- `tb/tb_ecc.sv`: every single flip and every pair of flips, on 100 data words
- `tb/tb_axil_ecc_mem.sv`: directed and random AXI traffic against a reference model, with bits flipped inside the memory
- `uvm/`: UVM testbench

## UVM testbench

```text
sequences --> sequencer --> driver --> AXI bus --> memory
                                          |
                                       monitor --> scoreboard --> coverage
```

- **Sequences:** each of the 39 bit positions flipped, pairs of flips, and 5000 random items that include simultaneous reads and writes.
- **Upsets:** the driver asks the top module to flip bits in the stored word, as radiation would.
- **Scoreboard:** predicts data, response and error pulses from the data written and the bits flipped. It does not use the ECC code.
- **Assertions:** valid and its payload hold until ready, on all five AXI channels.
- **Coverage:** access type against number of flips, every corrected position for reads and partial writes, every strobe pattern, address and data order, and first and last word. The test fails below 100%.

## Run the tests

With Verilator 5, the two basic testbenches:

```sh
make test
```

The UVM testbench needs Verilator 5.054 or later and a copy of UVM. See the `uvm` target in the `Makefile`.

With Vivado, all three testbenches and implementation, from the repository root:

```sh
vivado -mode batch -source scripts/vivado.tcl
```

## Results

Vivado 2024.1 with UVM 1.2:

| Test | Result |
|---|---|
| `tb_ecc` | 78,100 checks, 0 errors |
| `tb_axil_ecc_mem` | 1,333 reads and 1,663 writes, 0 errors |
| `tb_uvm` | 2,917 reads and 2,952 writes, 871 upsets, 0 errors, 100% functional coverage |

Ten bugs planted in the design one at a time were all detected by the UVM testbench, run in Verilator.

The 1024-word memory meets timing at 100 MHz on an Artix-7 35T, with about 2 ns of setup slack, and uses 1.5 block RAMs. It was placed and routed out of context, so this does not include paths to the pins.

## Limitations

- One transaction is processed at a time.
- A read returns corrected data but does not write it back, so a second flip in the same word can make it uncorrectable.
- Three or more flips in one word can be miscorrected.
- The testbench resets the memory only at the start, not during traffic.
