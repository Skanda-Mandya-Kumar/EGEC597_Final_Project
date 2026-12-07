# Select fpga_workload in a wrapper script; configure the existing GUI project.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open picorv32_demo first"}
if {[get_property NAME [current_project]] ne "picorv32_demo"} {error "Open the original picorv32_demo project"}
catch {close_sim}
set mapping [dict create aes_like nexys4ddr_aes_top coremark nexys4ddr_coremark_top embench_crc32 nexys4ddr_embench_top]
if {![info exists fpga_workload] || ![dict exists $mapping $fpga_workload]} {error "Select a workload with a prepare wrapper"}
set top [dict get $mapping $fpga_workload]
set firmware [file join $root benchmarks fpga_images $fpga_workload firmware.mem]
if {![file exists $firmware]} {error "FPGA firmware missing; run build.py all --profile fpga --local-scale 1"}
foreach filename {picorv32.v cache_security_monitor.v soc_top.v backing_memory.v nexys4ddr_top.v nexys4ddr_aes_top.v nexys4ddr_coremark_top.v nexys4ddr_embench_top.v} {
 set path [file join $root rtl $filename]
 if {[llength [get_files -quiet [list $path]]]==0} {add_files [list $path]}
}
set xdc [file join $root constraints nexys4ddr.xdc]
if {[llength [get_files -quiet [list $xdc]]]==0} {add_files -fileset constrs_1 [list $xdc]}
set_property part xc7a100tcsg324-1 [current_project]
set_property board_part {} [current_project]
set_property top $top [get_filesets sources_1]
set_property generic {} [get_filesets sources_1]
set_property file_type Verilog [get_files *.v]
update_compile_order -fileset sources_1
puts "Selected FPGA workload: $fpga_workload; hardware top: $top"
puts "Firmware is embedded by INIT_FILE, not simulation plusargs."
puts "Reset synthesis/implementation runs, then click Generate Bitstream."
