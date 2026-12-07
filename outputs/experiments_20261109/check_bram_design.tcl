# Isolated verification; leaves the user's open project/runs untouched.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take}
set project [file join $root PicoRV32_Project]
set out [file join $root outputs experiments_20261109 bram_verification]
file mkdir $out
create_project -in_memory -part xc7a100tcsg324-1
set files {}
foreach name {picorv32 backing_memory cache_security_monitor benchmark_repeat soc_top uart_tx uart_metrics nexys4ddr_uart_top nexys4ddr_aes_uart_top} {
 lappend files [file join $project rtl ${name}.v]
}
set ip [file join $project picorv32_demo picorv32_demo.gen sources_1 ip clk_50m]
lappend files [file join $ip clk_50m.v] [file join $ip clk_50m_clk_wiz.v]
read_verilog $files
synth_design -top nexys4ddr_aes_uart_top -part xc7a100tcsg324-1 -generic {SECURITY_MODE=0 AUTO_REPEAT=1 POLICY=0}
report_utilization -file [file join $out aes_m0_synth_utilization.rpt]
write_checkpoint -force [file join $out aes_m0_synth.dcp]
read_xdc [list [file join $project constraints nexys4ddr.xdc]]
read_xdc [list [file join $project constraints uart.xdc]]
opt_design
report_utilization -file [file join $out aes_m0_utilization.rpt]
report_drc -file [file join $out aes_m0_drc.rpt]
write_checkpoint -force [file join $out aes_m0_opt.dcp]
puts {CHECKPOINT: full-design synthesis/optimization finished.}
