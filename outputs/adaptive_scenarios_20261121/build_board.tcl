source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/adaptive_scenarios_20261121/setup_board.tcl}
set reports [file join $root outputs adaptive_scenarios_20261121 board_reports]
file mkdir $reports
launch_runs synth_1 -jobs 2
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne {100%}} {error {Synthesis failed}}
launch_runs impl_1 -to_step route_design -jobs 2
wait_on_run impl_1
if {[get_property PROGRESS [get_runs impl_1]] ne {100%}} {error {Implementation failed}}
open_run impl_1
report_timing_summary -file [file join $reports timing.rpt]
report_utilization -file [file join $reports utilization.rpt]
report_drc -file [file join $reports drc.rpt]
if {[llength [get_timing_paths -quiet -delay_type max -slack_lesser_than 0 -max_paths 1]] || [llength [get_timing_paths -quiet -delay_type min -slack_lesser_than 0 -max_paths 1]]} {
 error {Timing failed. See board_reports; bitstream not exported.}
}
write_bitstream -force [file join $reports adaptive_demo.bit]
puts {Built adaptive_demo.bit. No FPGA has been programmed.}
