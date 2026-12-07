set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize [file join $root .. outputs]]
create_project -in_memory -part xc7a100tcsg324-1
read_verilog [list [file join $root rtl picorv32.v] [file join $root rtl backing_memory.v] [file join $root rtl cache_security_monitor.v] [file join $root rtl soc_top.v] [file join $root rtl nexys4ddr_top.v]]
read_xdc [file join $root constraints nexys4ddr.xdc]
synth_design -top nexys4ddr_top -part xc7a100tcsg324-1
opt_design
place_design
phys_opt_design
route_design
report_utilization -file [file join $out utilization.txt]
report_timing_summary -file [file join $out timing_summary.txt]
report_drc -file [file join $out design_rule_checks.txt]
write_checkpoint -force [file join $out nexys4ddr_routed.dcp]
set setup_paths [get_timing_paths -delay_type max -max_paths 1]
set hold_paths [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup_paths] == 0 || [llength $hold_paths] == 0} {error "Missing timing paths"}
if {[get_property SLACK $setup_paths] < 0 || [get_property SLACK $hold_paths] < 0} {error "Timing failed; review timing_summary.txt"}
write_bitstream -force [file join $out nexys4ddr_top.bit]
puts "BUILD_PASS: implementation and bitstream complete"
