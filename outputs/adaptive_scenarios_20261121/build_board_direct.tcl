# Fallback for systems where Windows Script Host cannot launch Vivado runs.
# First source setup_board.tcl once to generate the clock wizard sources.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take}
cd $root
set reports [file join $root outputs adaptive_scenarios_20261121 board_reports]
file mkdir $reports
foreach name {picorv32 backing_memory cache_security_monitor soc_top cache_board_stimulus nexys4ddr_adaptive_demo_top uart_metrics uart_tx} {
 read_verilog [list [file join $root PicoRV32_Project rtl ${name}.v]]
}
set clockdir [file join $root work adaptive_board adaptive_board.gen sources_1 ip clk_50m]
read_verilog [list [file join $clockdir clk_50m.v] [file join $clockdir clk_50m_clk_wiz.v]]
read_xdc [list [file join $root outputs cache_lab constraints nexys4ddr.xdc]]
read_xdc [list [file join $root outputs uart uart.xdc]]
synth_design -top nexys4ddr_adaptive_demo_top -part xc7a100tcsg324-1
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
opt_design
place_design
phys_opt_design
route_design
report_timing_summary -file [file join $reports timing.rpt]
report_utilization -file [file join $reports utilization.rpt]
report_drc -file [file join $reports drc.rpt]
write_checkpoint -force [file join $reports adaptive_demo_routed.dcp]
if {[llength [get_timing_paths -quiet -delay_type max -slack_lesser_than 0 -max_paths 1]] || [llength [get_timing_paths -quiet -delay_type min -slack_lesser_than 0 -max_paths 1]]} {
 error {Timing failed. See board_reports; bitstream not exported.}
}
write_bitstream -force [file join $reports adaptive_demo.bit]
puts {Built adaptive_demo.bit. No FPGA has been programmed.}
