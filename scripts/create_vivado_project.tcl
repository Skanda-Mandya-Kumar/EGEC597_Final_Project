# Create a portable Nexys 4 DDR project without requiring installed board files.
# Usage: vivado -mode batch -source scripts/create_vivado_project.tcl -tclargs coremark 3 0 1
# Arguments: workload, security mode, base replacement policy, automatic repeat.
set repo [file normalize [file join [file dirname [info script]] ..]]
set workload aes_like
set security 3
set policy 0
set repeat_runs 1
if {[llength $argv] > 0} {set workload [lindex $argv 0]}
if {[llength $argv] > 1} {set security [lindex $argv 1]}
if {[llength $argv] > 2} {set policy [lindex $argv 2]}
if {[llength $argv] > 3} {set repeat_runs [lindex $argv 3]}
if {$workload ni {aes_like coremark embench_crc32}} {error "Choose aes_like, coremark or embench_crc32"}
if {$security ni {0 1 2 3} || $policy ni {0 1 2 3} || $repeat_runs ni {0 1}} {error "Invalid mode, policy or repeat option"}
# SECURITY_MODE=2 enables partitioning; its fixed Hardened configuration also needs random POLICY=2.
if {$security == 2} {set policy 2}
set project_dir [file join $repo build ${workload}_m${security}_p${policy}]
create_project -force cache_project $project_dir -part xc7a100tcsg324-1
set rtl [file join $repo PicoRV32_Project rtl]
set firmware [file join $repo PicoRV32_Project benchmarks fpga_images $workload firmware.mem]
if {![file exists $firmware]} {error "Missing firmware image: $firmware"}
foreach name {picorv32 backing_memory cache_security_monitor soc_top benchmark_repeat uart_tx uart_metrics nexys4ddr_uart_top} {
    add_files -norecurse [list [file join $rtl ${name}.v]]
}
# Generate a wrapper with a clone-relative, resolved firmware filename.
set ids [dict create aes_like 1 coremark 2 embench_crc32 3]
set wrapper [file join $project_dir project_top.v]
set out [open $wrapper w]
puts $out {// Generated project wrapper. Change the Tcl arguments to select an experiment.}
puts $out {module project_top(input wire CLK100MHZ, CPU_RESETN, output wire [7:0] LED, output wire UART_TX);}
puts $out [format {nexys4ddr_uart_top #(.WORKLOAD_ID(%d),.SECURITY_MODE(%d),.POLICY(%d),.AUTO_REPEAT(%d),.FIRMWARE_FILE("%s")) system(.CLK100MHZ(CLK100MHZ),.CPU_RESETN(CPU_RESETN),.LED(LED),.UART_TX(UART_TX));} [dict get $ids $workload] $security $policy $repeat_runs [string map {\\ /} $firmware]]
puts $out {endmodule}
close $out
add_files -norecurse [list $wrapper]
add_files -fileset constrs_1 -norecurse [list [file join $repo PicoRV32_Project constraints nexys4ddr.xdc] [file join $repo PicoRV32_Project constraints uart.xdc]]
create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_50m
set_property -dict [list CONFIG.PRIM_IN_FREQ {100.000} CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {50.000} CONFIG.USE_RESET {true} CONFIG.RESET_TYPE {ACTIVE_HIGH} CONFIG.USE_LOCKED {true}] [get_ips clk_50m]
generate_target all [get_ips clk_50m]
set_property top project_top [get_filesets sources_1]
set_property target_simulator XSim [current_project]
set_property file_type Verilog [get_files *.v]
# Voltage properties are evaluated with the design, not during project creation.
set voltage_xdc [file join $project_dir board_voltage.xdc]
set out [open $voltage_xdc w]
puts $out {set_property CFGBVS VCCO [current_design]}
puts $out {set_property CONFIG_VOLTAGE 3.3 [current_design]}
close $out
add_files -fileset constrs_1 -norecurse [list $voltage_xdc]
update_compile_order -fileset sources_1
puts "Project created: [file join $project_dir cache_project.xpr]"
puts "Open this project in Vivado, then synthesize, implement and inspect timing before programming."
