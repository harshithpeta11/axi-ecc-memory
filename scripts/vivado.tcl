# Simulates the basic and UVM testbenches, then places and routes the memory out of context
# (as a block inside a larger design, so its AXI ports need no pins).
# From the repository root: vivado -mode batch -source scripts/vivado.tcl
set part xc7a35tcpg236-1

create_project axi_ecc_memory vivado -part $part -force
add_files [list rtl/ecc_pkg.sv rtl/axil_ecc_mem.sv]
add_files -fileset constrs_1 constraints/clock.xdc
add_files -fileset sim_1 [list tb/tb_ecc.sv tb/tb_axil_ecc_mem.sv \
    uvm/axil_if.sv uvm/ecc_uvm_pkg.sv uvm/tb_uvm.sv]
set_property include_dirs [file normalize uvm] [get_filesets sim_1]
set_property top axil_ecc_mem [current_fileset]
set_property -name {xsim.simulate.runtime} -value all -objects [get_filesets sim_1]

foreach tb {tb_ecc tb_axil_ecc_mem tb_uvm} {
    set_property top $tb [get_filesets sim_1]
    update_compile_order -fileset sim_1
    launch_simulation
    close_sim
}

synth_design -top axil_ecc_mem -part $part -mode out_of_context
opt_design
place_design
route_design
file mkdir reports
report_timing_summary -file reports/timing.rpt
report_utilization    -file reports/utilization.rpt
puts "SCRIPT FINISHED"
