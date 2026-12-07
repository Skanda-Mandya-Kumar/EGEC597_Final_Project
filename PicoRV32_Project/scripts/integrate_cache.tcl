# Run this in the ALREADY OPEN picorv32_demo project.
set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open picorv32_demo.xpr first"}
if {[get_property NAME [current_project]] ne "picorv32_demo"} {error "Open the original picorv32_demo project first"}
foreach path [list [file join $root rtl cache_security_monitor.v] [file join $root rtl backing_memory.v] [file join $root sim tb_soc_cache.v]] {
 if {[llength [get_files -quiet [list $path]]]==0} {
  if {[file tail $path] eq "tb_soc_cache.v"} {add_files -fileset sim_1 [list $path]} else {add_files [list $path]}
 }
}
set_property file_type Verilog [get_files *.v]
set_property top nexys4ddr_top [get_filesets sources_1]
set_property top tb_soc_cache [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Integrated cache enabled in the original PicoRV32 project. Run behavioral simulation before rebuilding the bitstream."

