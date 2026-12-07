set root [file normalize [file dirname [info script]]]
create_project cache_lab [file join $root vivado] -part xc7a100tcsg324-1
add_files [glob [file join $root rtl *.v]]
add_files -fileset sim_1 [glob [file join $root sim *.v]]
add_files -fileset constrs_1 [file join $root constraints nexys4ddr.xdc]
set_property file_type Verilog [get_files *.v]
set_property top nexys4ddr_top [get_filesets sources_1]
set_property top tb_cache [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
