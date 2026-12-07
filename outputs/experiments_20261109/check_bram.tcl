set root {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take}
set out [file join $root outputs experiments_20261109 bram_verification]
file mkdir $out
create_project -in_memory -part xc7a100tcsg324-1
read_verilog [list [file join $root PicoRV32_Project rtl backing_memory.v] [file join $root outputs experiments_20261109 probe_bram.v]]
synth_design -top probe_bram -part xc7a100tcsg324-1
report_utilization -file [file join $out memory_utilization.rpt]
write_checkpoint -force [file join $out memory_synth.dcp]
set blocks [get_cells -hier -filter {REF_NAME =~ RAMB*}]
set distributed [get_cells -hier -filter {REF_NAME =~ RAM64* || REF_NAME =~ RAM32*}]
puts "BRAM_PROBE block_cells=[llength $blocks] distributed_cells=[llength $distributed]"
if {[llength $blocks]==0 || [llength $distributed]>100} {error {Large backing memory still failed BRAM mapping}}
puts {PASS: memory maps to block RAM}
