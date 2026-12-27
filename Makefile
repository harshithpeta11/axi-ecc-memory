# make test: the two basic testbenches, with Verilator 5.x.
RTL := rtl/ecc_pkg.sv rtl/axil_ecc_mem.sv

test:
	@mkdir -p build; set -e; for tb in tb_ecc tb_axil_ecc_mem; do \
	  echo "== $$tb"; \
	  verilator --binary --timing --assert --top-module $$tb \
	    --Mdir build/$$tb $(RTL) tb/$$tb.sv > /dev/null; \
	  ./build/$$tb/V$$tb; \
	done

# UVM test. Needs Verilator 5.054 or later, and UVM from the uvm-2017-1.0-vlt
# branch of github.com/chipsalliance/uvm-verilator: make uvm UVM_HOME=<clone>
uvm:
	@mkdir -p build
	verilator --binary -j 0 --timing --assert -Wno-fatal -Wno-lint -Wno-style \
	  --timescale 1ns/1ps +define+UVM_NO_DPI +incdir+$(UVM_HOME)/src +incdir+uvm \
	  --top-module tb_uvm --Mdir build/tb_uvm $(UVM_HOME)/src/uvm_pkg.sv $(RTL) \
	  uvm/axil_if.sv uvm/ecc_uvm_pkg.sv uvm/tb_uvm.sv > /dev/null
	./build/tb_uvm/Vtb_uvm

clean:
	rm -rf build

.PHONY: test uvm clean
