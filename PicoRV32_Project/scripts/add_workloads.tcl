set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open picorv32_demo first"}
set tb [file join $root sim tb_workloads.v]
if {[llength [get_files -quiet [list $tb]]]==0} {add_files -fileset sim_1 [list $tb]}
set_property file_type Verilog [get_files *.v]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Workload testbench added. Use benchmarks/run.py for separate images and output folders."
