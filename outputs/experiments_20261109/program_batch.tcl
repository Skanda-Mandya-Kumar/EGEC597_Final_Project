if {[llength $argv]!=2} {error {Usage: program_batch.tcl aes|coremark|embench 0|1|2|3}}
set workload [lindex $argv 0]
set mode [lindex $argv 1]
source {C:/Users/SKANDA MK/Documents/Codex/2026-10-01/take/outputs/experiments_20261109/program_one.tcl}
