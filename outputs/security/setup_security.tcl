# Run in the Tcl Console of the OPEN existing Vivado project.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project}
foreach name {benchmark_repeat cache_security_monitor soc_top uart_tx uart_metrics nexys4ddr_uart_top nexys4ddr_aes_uart_top nexys4ddr_coremark_uart_top nexys4ddr_embench_uart_top} {
 set f [file join $root rtl ${name}.v]
 if {[llength [get_files -quiet [list $f]]] == 0} {add_files -norecurse [list $f]}
}
set xdc [file join $root constraints uart.xdc]
if {[llength [get_files -quiet [list $xdc]]] == 0} {add_files -fileset constrs_1 -norecurse [list $xdc]}
if {[llength [get_ips -quiet clk_50m]] == 0} {
 create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_50m
}
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_RESET {true} CONFIG.RESET_TYPE {ACTIVE_HIGH} CONFIG.USE_LOCKED {true}] [get_ips clk_50m]
generate_target all [get_ips clk_50m]
set_property top nexys4ddr_aes_uart_top [get_filesets sources_1]
set_property generic {SECURITY_MODE=3 POLICY=0} [get_filesets sources_1]
update_compile_order -fileset sources_1
puts {Security setup complete. AES adaptive mode selected. Reset synthesis and rebuild.}

