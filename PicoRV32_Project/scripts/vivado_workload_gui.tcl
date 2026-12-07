# Set workload_name before sourcing this script in the original Vivado project.
if {![info exists workload_name] || $workload_name ni {aes_like coremark embench_crc32}} {
 error "Select aes_like, coremark or embench_crc32 with one of the wrapper scripts"
}
set workload_root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {error "Open picorv32_demo.xpr first"}
if {[get_property NAME [current_project]] ne "picorv32_demo"} {error "Open your original picorv32_demo project"}
catch {close_sim}
set workload_image [file join $workload_root benchmarks images $workload_name firmware.hex]
if {![file exists $workload_image]} {error "Firmware image missing; run benchmarks/build.py first"}
set workload_stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set workload_out [file normalize [file join $workload_root .. outputs vivado_workloads $workload_name $workload_stamp]]
file mkdir $workload_out
file copy $workload_image [file join $workload_out firmware.hex]
file copy [file join $workload_root benchmarks images $workload_name manifest.json] [file join $workload_out firmware_manifest.json]
foreach path [list [file join $workload_root rtl backing_memory.v] [file join $workload_root sim tb_workloads.v]] {
 if {[llength [get_files -quiet [list $path]]]==0} {
  if {[file tail $path] eq "tb_workloads.v"} {add_files -fileset sim_1 [list $path]} else {add_files [list $path]}
 }
}
set_property target_simulator XSim [current_project]
set_property top tb_workloads [get_filesets sim_1]
set_property file_type Verilog [get_files *.v]
# Use the testbench's documented defaults; remove stale generic overrides.
set_property generic {} [get_filesets sim_1]
set_property xsim.elaborate.debug_level typical [get_filesets sim_1]
set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
# Force explicit quoting for paths containing spaces. These are XSim arguments,
# not file lists passed to add_files.
set workload_options [format {-testplusarg "FIRMWARE=%s" -testplusarg "OUTDIR=%s" -testplusarg "TRACE=1" -testplusarg "TIMEOUT=500000000" -onfinish stop} [file join $workload_out firmware.hex] $workload_out]
set_property xsim.simulate.xsim.more_options $workload_options [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
set status_file [open [file join $workload_out vivado_run_status.txt] w]
puts $status_file "Workload: $workload_name"
puts $status_file "Simulator: Vivado XSim [version -short]"
puts $status_file "Status: prepared; NOT YET VALIDATED"
puts $status_file "Sets=16 ways=4 line_bytes=16 policy=LRU latency=10 cycles/word clock=100MHz memory=512KB"
puts $status_file "Firmware conditions: see firmware_manifest.json"
close $status_file
set workload_simdir [file join [get_property DIRECTORY [current_project]] "[get_property NAME [current_project]].sim" sim_1 behav xsim]
launch_simulation -mode behavioral
# Record just useful signals. Avoid logging the entire 512KB RAM hierarchy.
foreach signal {
 /tb_workloads/clk /tb_workloads/resetn /tb_workloads/measuring
 /tb_workloads/done /tb_workloads/result /tb_workloads/trap
 /tb_workloads/dut/cpu/reg_pc
 /tb_workloads/dut/v /tb_workloads/dut/ins /tb_workloads/dut/a
 /tb_workloads/dut/ws /tb_workloads/dut/wd /tb_workloads/dut/rd /tb_workloads/dut/cr
 /tb_workloads/dut/state /tb_workloads/dut/rv /tb_workloads/dut/rr /tb_workloads/dut/ra
 /tb_workloads/hits /tb_workloads/misses /tb_workloads/evictions
 /tb_workloads/conflict /tb_workloads/stalls
} {
 if {[catch {log_wave $signal} wave_error]} {puts "Wave logging note: $wave_error"}
 if {[catch {add_wave $signal} wave_error]} {puts "Wave display note: $wave_error"}
}
proc finish_vivado_workload {} {
 global workload_out workload_simdir workload_name
 set metrics [file join $workload_out metrics.csv]
 if {![file exists $metrics]} {error "No metrics yet. Run all and check the PASS message"}
 set f [open $metrics r];set contents [read $f];close $f
 if {![regexp {validation_pass,1(?:\r?\n|$)} $contents]} {error "Workload has not validated; inspect Tcl Console"}
 # Save display layout, then close the simulator to flush the waveform database.
 catch {save_wave_config [file join $workload_out signals.wcfg]}
 close_sim
 foreach pattern {*.wdb *.log *.jou} {
  foreach path [glob -nocomplain -directory $workload_simdir $pattern] {
   file copy -force $path [file join $workload_out [file tail $path]]
  }
 }
 set f [open [file join $workload_out vivado_run_status.txt] a]
 puts $f "Status: PASSED; validation CSV confirmed; simulator closed and available logs/waveforms copied"
 close $f
 puts "Vivado results captured: $workload_out"
}
puts "Prepared $workload_name in Vivado. Enter: run all"
puts "After PASS, inspect waveforms, then enter: finish_vivado_workload"
puts "Results directory: $workload_out"
