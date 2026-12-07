# Creates a separate Nexys 4 DDR project; does not modify benchmark projects.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take}
cd $root
set dest [file join $root work adaptive_board]
create_project adaptive_board $dest -part xc7a100tcsg324-1 -force
set_property source_mgmt_mode None [current_project]
foreach name {picorv32 backing_memory cache_security_monitor soc_top cache_board_stimulus nexys4ddr_adaptive_demo_top uart_metrics uart_tx} {
 set rtlfile [file join $root PicoRV32_Project rtl ${name}.v]
 add_files -norecurse [list $rtlfile]
 set_property file_type Verilog [get_files [list $rtlfile]]
 set_property library xil_defaultlib [get_files [list $rtlfile]]
}
add_files -fileset constrs_1 -norecurse [list [file join $root outputs cache_lab constraints nexys4ddr.xdc] [file join $root outputs uart uart.xdc]]
create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_50m
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_RESET {true} CONFIG.RESET_TYPE {ACTIVE_HIGH} CONFIG.USE_LOCKED {true}] [get_ips clk_50m]
generate_target all [get_ips clk_50m]
set_property source_mgmt_mode None [current_project]
set_property top nexys4ddr_adaptive_demo_top [get_filesets sources_1]
set cfg [file join $dest board_config.xdc]
set fh [open $cfg w]
puts $fh {set_property CFGBVS VCCO [current_design]}
puts $fh {set_property CONFIG_VOLTAGE 3.3 [current_design]}
close $fh
add_files -fileset constrs_1 -norecurse [list $cfg]
update_compile_order -fileset sources_1
puts {Ready. Run synthesis, implementation and timing checks before Generate Bitstream.}
