# Batch alternative; does not modify the open GUI project or program a board.
set root [file normalize [file join [file dirname [info script]] ..]]
foreach {name top} {aes_like nexys4ddr_aes_top coremark nexys4ddr_coremark_top embench_crc32 nexys4ddr_embench_top} {
 set out [file normalize [file join $root .. outputs fpga_workloads $name [clock format [clock seconds] -format %Y%m%d_%H%M%S]]]
 file mkdir $out
 create_project -in_memory -part xc7a100tcsg324-1
 set files {}
 foreach file {picorv32.v cache_security_monitor.v soc_top.v backing_memory.v nexys4ddr_top.v nexys4ddr_aes_top.v nexys4ddr_coremark_top.v nexys4ddr_embench_top.v} {lappend files [file join $root rtl $file]}
 read_verilog $files
 read_xdc [file join $root constraints nexys4ddr.xdc]
 synth_design -top $top -part xc7a100tcsg324-1
 report_utilization -hierarchical -file [file join $out synthesis_utilization.rpt]
 if {[llength [get_cells -hier -filter {REF_NAME =~ RAMB*}]]==0} {error "No BRAM inferred; review memory synthesis"}
 opt_design
 place_design
 phys_opt_design
 route_design
 report_utilization -hierarchical -file [file join $out utilization.rpt]
 report_timing_summary -file [file join $out timing.rpt]
 report_drc -file [file join $out drc.rpt]
 report_power -file [file join $out estimated_power.rpt]
 set setup [get_timing_paths -delay_type max -max_paths 1]
 set hold [get_timing_paths -delay_type min -max_paths 1]
 if {[llength $setup]==0 || [llength $hold]==0} {error "Missing timing paths"}
 if {[get_property SLACK $setup]<0 || [get_property SLACK $hold]<0} {error "Timing failed for $name"}
 write_checkpoint -force [file join $out routed.dcp]
 write_bitstream -force [file join $out "$name.bit"]
 foreach file {firmware.mem manifest.json firmware.elf firmware.map} {file copy [file join $root benchmarks fpga_images $name $file] [file join $out $file]}
 puts "BITSTREAM_PASS: $name => $out"
 close_project
}
