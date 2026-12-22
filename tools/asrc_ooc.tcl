# Standalone worst-rate adapter. No PS or external I/O is touched.
set root [file normalize [file join [file dirname [info script]] ..]]
set dir [pwd]
cd $root/ip/adapters
read_verilog -sv [file join $::env(XILINX_VIVADO) data ip xpm xpm_memory hdl xpm_memory.sv]
read_verilog -sv ea_asrc48.sv
synth_design -top ea_asrc48 -part xc7z020clg400-1 -mode out_of_context -generic IN_HZ=192000
cd $dir
create_clock -period 10 [get_ports aclk]
set_input_delay -clock aclk 2 [get_ports -filter {DIRECTION == IN && NAME != aclk}]
set_output_delay -clock aclk 2 [all_outputs]
opt_design
place_design
phys_opt_design
route_design
report_utilization -file area.rpt
report_timing_summary -delay_type min_max -file timing.rpt
report_route_status -file route.rpt
report_drc -file drc.rpt
foreach mode {max min} {
 set path [get_timing_paths -delay_type $mode -max_paths 1]
 if {![llength $path]} {error "Missing timing path"}
 set slack [get_property SLACK $path]
 puts "ASRC_SLACK $mode $slack"
 if {$slack < 0} {error "Timing failure"}
}
puts ASRC_OOC_PASS
