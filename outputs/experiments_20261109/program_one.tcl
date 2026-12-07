# Before sourcing, set workload aes/coremark/embench and mode 0/1/2/3.
if {![info exists workload] || ![info exists mode]} {error {Set workload and mode first.}}
if {$workload ni {aes coremark embench} || $mode ni {0 1 2 3}} {error {Invalid workload/mode}}
set expdir {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109}
set bit [file join $expdir bitstreams ${workload}_m${mode}.bit]
if {![file exists $bit]} {error "Build this bitstream first: $bit"}
open_hw_manager
connect_hw_server
open_hw_target
set devices [get_hw_devices -quiet *xc7a100t*]
if {[llength $devices]!=1} {error {Expected exactly one Nexys 4 DDR xc7a100t device.}}
set device [lindex $devices 0]
current_hw_device $device
set_property PROGRAM.FILE $bit $device
program_hw_devices $device
puts "Programmed ${workload}_m${mode}. Start the matching COM10 capture."
