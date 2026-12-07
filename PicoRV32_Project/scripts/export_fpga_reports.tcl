# Run after successful implementation in the original project.
set root [file normalize [file join [file dirname [info script]] ..]]
set out [file normalize [file join $root .. outputs fpga_reports]]
file mkdir $out
open_run impl_1
report_utilization -hierarchical -file [file join $out utilization.rpt]
report_timing_summary -file [file join $out timing_summary.rpt]
report_clocks -file [file join $out clocks.rpt]
report_drc -file [file join $out drc.rpt]
# Estimated power from Vivado assumptions, not measured board power.
report_power -file [file join $out estimated_power.rpt]
puts "FPGA reports exported to $out"
