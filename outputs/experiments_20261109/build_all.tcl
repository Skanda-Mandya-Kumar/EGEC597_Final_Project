# Run inside your OPEN Vivado project. Builds 12 named images, no programming.
set expdir {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109}
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/security/setup_security.tcl}
file mkdir [file join $expdir bitstreams]
file mkdir [file join $expdir reports]
foreach workload {aes coremark embench} {
 foreach mode {0 1 2 3} {
  set top nexys4ddr_${workload}_uart_top
  set label ${workload}_m${mode}
  puts "BUILDING $label"
  set_property top $top [get_filesets sources_1]
  set_property generic "SECURITY_MODE=$mode POLICY=0 AUTO_REPEAT=1 SETS=16 WAYS=4 LINE_BYTES=16 PARTITION_WAYS=2 DOMAIN_BIT=16 MEMORY_LATENCY=10 SEC_WINDOW=128 SEC_MISS_LIMIT=64 SEC_EVICT_LIMIT=16 SEC_QUIET_WINDOWS=3 REPEAT_HOLD_CYCLES=100000000" [get_filesets sources_1]
  update_compile_order -fileset sources_1
  reset_run synth_1
  launch_runs synth_1 -jobs 2
  wait_on_run synth_1
  if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Synthesis failed: $label"}
  open_run synth_1
  report_utilization -file [file join $expdir reports ${label}_synth_utilization.rpt]
  close_design
  launch_runs impl_1 -to_step route_design -jobs 2
  wait_on_run impl_1
  if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {error "Implementation failed: $label"}
  open_run impl_1
  report_timing_summary -file [file join $expdir reports ${label}_timing.rpt]
  report_utilization -file [file join $expdir reports ${label}_utilization.rpt]
  report_drc -file [file join $expdir reports ${label}_drc.rpt]
  # Explicit setup/hold checks; report and stop rather than manufacture a passing result.
  if {[llength [get_timing_paths -quiet -delay_type max -slack_lesser_than 0 -max_paths 1]] ||
      [llength [get_timing_paths -quiet -delay_type min -slack_lesser_than 0 -max_paths 1]]} {
   error "Timing failed for $label. See its reports; bitstream not exported."
  }
  write_bitstream -force [file join $expdir bitstreams ${label}.bit]
  close_design
 }
}
puts {All 12 bitstreams and reports exported. Use program_one.tcl to select one.}
