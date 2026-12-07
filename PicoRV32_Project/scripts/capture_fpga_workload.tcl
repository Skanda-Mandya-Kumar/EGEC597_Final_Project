set root [file normalize [file join [file dirname [info script]] ..]]
set selected [get_property top [get_filesets sources_1]]
set mapping [dict create nexys4ddr_aes_top aes_like nexys4ddr_coremark_top coremark nexys4ddr_embench_top embench_crc32]
if {![dict exists $mapping $selected]} {error "Select and build a workload hardware top first"}
set name [dict get $mapping $selected]
set run [get_runs impl_1]
if {[get_property NEEDS_REFRESH $run]} {error "Implementation is stale; rebuild first"}
set build_dir [get_property DIRECTORY $run]
set bit [file join $build_dir "$selected.bit"]
if {![file exists $bit]} {error "No bitstream found; Generate Bitstream must succeed first"}
open_run impl_1
set setup [get_timing_paths -delay_type max -max_paths 1]
set hold [get_timing_paths -delay_type min -max_paths 1]
if {[llength $setup]==0 || [llength $hold]==0} {error "Missing timing paths"}
if {[get_property SLACK $setup]<0 || [get_property SLACK $hold]<0} {error "Timing failed; review before programming FPGA"}
set out [file normalize [file join $root .. outputs fpga_workloads $name [clock format [clock seconds] -format %Y%m%d_%H%M%S]]]
file mkdir $out
report_utilization -hierarchical -file [file join $out utilization.rpt]
report_timing_summary -file [file join $out timing.rpt]
report_drc -file [file join $out drc.rpt]
report_power -file [file join $out estimated_power.rpt]
file copy $bit [file join $out "$name.bit"]
foreach file {firmware.mem manifest.json firmware.elf firmware.map} {
 file copy [file join $root benchmarks fpga_images $name $file] [file join $out $file]
}
puts "Saved bitstream and implementation reports: $out"
