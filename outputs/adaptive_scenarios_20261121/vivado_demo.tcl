# Standalone simulation project: does not edit the existing benchmark project.
set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take}
set out [file join $root outputs adaptive_scenarios_20261121]
cd $out
set scenario 2
set seed 512236262
if {[llength $argv]>0} {set scenario [lindex $argv 0]}
if {[llength $argv]>1} {set seed [lindex $argv 1]}
if {$scenario ni {0 1 2 3 4 5}} {error {Scenario must be 0..5}}
create_project adaptive_demo [file join $root work sec21] -part xc7a100tcsg324-1 -force
set_property source_mgmt_mode None [current_project]
foreach name {picorv32 backing_memory cache_security_monitor soc_top} {
 add_files -norecurse [list [file join $root PicoRV32_Project rtl ${name}.v]]
}
add_files -fileset sim_1 -norecurse [list [file join $root PicoRV32_Project sim tb_adaptive_scenarios.v]]
set_property file_type Verilog [get_files *.v]
set_property library xil_defaultlib [get_files *.v]
set_property source_set sources_1 [get_filesets sim_1]
set_property top soc_top [get_filesets sources_1]
set_property top tb_adaptive_scenarios [get_filesets sim_1]
set_property target_simulator XSim [current_project]
set_property xsim.simulate.runtime {0ns} [get_filesets sim_1]
set_property -dict [list xsim.simulate.xsim.more_options "-testplusarg CASE=$scenario -testplusarg SEED=$seed"] [get_filesets sim_1]
update_compile_order -fileset sim_1
launch_simulation -simset sim_1 -mode behavioral
foreach signal {security_level security_random security_partition_requested security_partition hits misses evictions writebacks stall_cycles security_transitions security_flushes state} {
 add_wave /tb_adaptive_scenarios/dut/$signal
 log_wave /tb_adaptive_scenarios/dut/$signal
}
add_wave /tb_adaptive_scenarios/phase
add_wave /tb_adaptive_scenarios/dut/monitor/idle_count
log_wave /tb_adaptive_scenarios/dut/monitor/*
run all
puts {Simulation finished. Inspect the waveform and PASS line; this is synthetic RTL stimulus.}
