# Run after setup_security.tcl in the open Vivado project.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/PicoRV32_Project}
foreach name {tb_security_monitor tb_security_fixed tb_security_cache tb_security_adaptive tb_security_uart tb_security_aes} {
 set f [file join $root sim ${name}.v]
 if {[llength [get_files -quiet [list $f]]]==0} {add_files -fileset sim_1 -norecurse [list $f]}
}
set_property top tb_security_adaptive [get_filesets sim_1]
set_property generic {} [get_filesets sim_1]
update_compile_order -fileset sim_1
puts {Directed adaptive test selected. Click Run Behavioral Simulation, then Run All.}
