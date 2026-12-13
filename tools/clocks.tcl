file mkdir build/clocks
foreach mode {1 2} {
 create_project -in_memory -part xc7z020clg400-1
 read_verilog ip/hdl/ea_clock.v
 synth_design -top ea_clock -mode out_of_context -generic SOURCE=$mode
 create_clock -period 10.0 [get_ports refclk]
 set_input_jitter [get_clocks refclk] 0.300
 opt_design
 place_design
 route_design
 report_clocks -file build/clocks/$mode.clocks.rpt
 report_clock_networks -file build/clocks/$mode.net.rpt
 report_drc -file build/clocks/$mode.drc.rpt
 report_timing_summary -file build/clocks/$mode.timing.rpt
 puts "CLOCK_ROUTED $mode"
 close_project
}
