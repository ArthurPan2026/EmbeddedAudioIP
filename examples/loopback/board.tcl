set rate 48000
if {[llength $argv]} {set rate [lindex $argv 0]}
set depth 32
if {[llength $argv]>1} {set depth [lindex $argv 1]}
set root [pwd]
set short [expr {[llength $argv] == 3 && [lindex $argv 2] eq "short"}]
set base $root/build/ea101/final
if {$short} {
 if {$rate!=48000 || $depth!=32} {error "short profile requires 48000 32"}
 set base $root/build/ea120
}
set out $base/r${rate}_$depth
file mkdir $out
create_project -force audio $out -part xc7z020clg400-1
set_property board_part digilentinc.com:zybo-z7-20:part0:1.2 [current_project]
set_property target_language Verilog [current_project]
set repo $base/ip_repo
if {$short} {
 set repo $base/embedded-audio-ip/ip_repo
 set fd [open $repo/ArthurPanFPGA/embedded_audio_ip/component.xml r]
 set xml [read $fd]
 close $fd
 if {![regexp {coreRevision>5<} $xml]} {error "expected revision 5"}
 set src $base/embedded-audio-ip/ip/adapters
 add_files [list examples/loopback/short_probe.v $src/ea_asrc48.sv $src/ea_evip_ref.sv $src/ea_44100.mem]
 set_property XPM_LIBRARIES {XPM_MEMORY} [current_project]
}
set_property ip_repo_paths $repo [current_project]
update_ip_catalog
add_files examples/loopback/probe.v
create_bd_design ea_system
set ps [create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 ps]
apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config {make_external "FIXED_IO, DDR" apply_board_preset "1" Master "Disable" Slave "Disable"} $ps
set_property -dict {CONFIG.PCW_USE_M_AXI_GP0 1 CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ 100 CONFIG.PCW_I2C0_PERIPHERAL_ENABLE 1 CONFIG.PCW_I2C0_I2C0_IO EMIO} $ps
make_bd_intf_pins_external [get_bd_intf_pins ps/IIC_0]
set_property name audio_iic [get_bd_intf_ports IIC_0*]
create_bd_cell -type ip -vlnv ArthurPanFPGA:audio:embedded_audio_ip:1.0 audio
set_property -dict [list CONFIG.RATE $rate CONFIG.DEPTH $depth CONFIG.RX_DEPTH 32 CONFIG.MON_DEPTH 32] [get_bd_cells audio]
if {$short} {
 set_property -dict {CONFIG.CLOCK_SOURCE 1 CONFIG.BITS 24 CONFIG.SLOT 32} [get_bd_cells audio]
 create_bd_cell -type module -reference short_probe tone
} else {create_bd_cell -type module -reference probe tone}
create_bd_cell -type ip -vlnv xilinx.com:ip:axi_interconnect:2.1 ctrl
set_property CONFIG.NUM_MI [expr {$short?4:3}] [get_bd_cells ctrl]
create_bd_cell -type ip -vlnv xilinx.com:ip:proc_sys_reset:5.0 rst
connect_bd_intf_net [get_bd_intf_pins ps/M_AXI_GP0] [get_bd_intf_pins ctrl/S00_AXI]
connect_bd_intf_net [get_bd_intf_pins ctrl/M00_AXI] [get_bd_intf_pins audio/s_axi]
foreach {i dev dir addr} {1 gen OUTPUT 0x41200000 2 rec INPUT 0x41210000} {
 create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 $dev
 set_property -dict [list CONFIG.C_IS_DUAL 1 CONFIG.C_GPIO_WIDTH 32 CONFIG.C_GPIO2_WIDTH 32 CONFIG.C_ALL_${dir}S 1 CONFIG.C_ALL_${dir}S_2 1] [get_bd_cells $dev]
 connect_bd_intf_net [get_bd_intf_pins ctrl/M0${i}_AXI] [get_bd_intf_pins $dev/S_AXI]
 connect_bd_net [get_bd_pins ps/FCLK_CLK0] [get_bd_pins $dev/s_axi_aclk] [get_bd_pins ctrl/M0${i}_ACLK]
 connect_bd_net [get_bd_pins rst/peripheral_aresetn] [get_bd_pins $dev/s_axi_aresetn] [get_bd_pins ctrl/M0${i}_ARESETN]
 assign_bd_address -offset $addr -range 64K -target_address_space [get_bd_addr_spaces ps/Data] [get_bd_addr_segs $dev/S_AXI/Reg]
}
if {$short} {
 create_bd_cell -type ip -vlnv xilinx.com:ip:axi_gpio:2.0 diag
 set_property -dict {CONFIG.C_IS_DUAL 1 CONFIG.C_GPIO_WIDTH 32 CONFIG.C_GPIO2_WIDTH 32 CONFIG.C_ALL_OUTPUTS 1 CONFIG.C_ALL_INPUTS_2 1} [get_bd_cells diag]
 connect_bd_intf_net [get_bd_intf_pins ctrl/M03_AXI] [get_bd_intf_pins diag/S_AXI]
 connect_bd_net [get_bd_pins ps/FCLK_CLK0] [get_bd_pins diag/s_axi_aclk] [get_bd_pins ctrl/M03_ACLK]
 connect_bd_net [get_bd_pins rst/peripheral_aresetn] [get_bd_pins diag/s_axi_aresetn] [get_bd_pins ctrl/M03_ARESETN]
 assign_bd_address -offset 0x41220000 -range 64K -target_address_space [get_bd_addr_spaces ps/Data] [get_bd_addr_segs diag/S_AXI/Reg]
 foreach {x y} {diag/gpio_io_o tone/control diag/gpio2_io_i tone/report_out audio/sample_ce tone/sample_ce} {
  connect_bd_net [get_bd_pins $x] [get_bd_pins $y]
 }
}
foreach {x y} {gen/gpio_io_o dl gen/gpio2_io_o dr rec/gpio_io_i ql rec/gpio2_io_i qr audio/s_axis_pcm_tx_tdata dout audio/s_axis_pcm_tx_tvalid vout audio/s_axis_pcm_tx_tready rout audio/m_axis_pcm_rx_tdata din audio/m_axis_pcm_rx_tvalid vin audio/m_axis_pcm_rx_tready rin audio/m_axis_pcm_monitor_tready mready} {
 connect_bd_net [get_bd_pins $x] [get_bd_pins tone/$y]
}
foreach pin {ps/M_AXI_GP0_ACLK ctrl/ACLK ctrl/S00_ACLK ctrl/M00_ACLK rst/slowest_sync_clk audio/aclk audio/audio_ref_clk tone/aclk} {
 connect_bd_net [get_bd_pins ps/FCLK_CLK0] [get_bd_pins $pin]
}
connect_bd_net [get_bd_pins ps/FCLK_RESET0_N] [get_bd_pins rst/ext_reset_in]
foreach pin {ctrl/ARESETN ctrl/S00_ARESETN ctrl/M00_ARESETN audio/aresetn tone/aresetn} {
 connect_bd_net [get_bd_pins rst/peripheral_aresetn] [get_bd_pins $pin]
}
create_bd_cell -type ip -vlnv xilinx.com:ip:xlconstant:1.1 one
foreach pin {rst/dcm_locked} {
 connect_bd_net [get_bd_pins one/dout] [get_bd_pins $pin]
}
foreach pin {mclk_out bclk tx_lrclk rx_lrclk tx_sdata rx_sdata codec_muten} {
 set direction [expr {$pin eq "rx_sdata" ? "I" : "O"}]
 connect_bd_net [create_bd_port -dir $direction $pin] [get_bd_pins audio/$pin]
}
assign_bd_address -offset 0x43C00000 -range 4K -target_address_space [get_bd_addr_spaces ps/Data] [get_bd_addr_segs -of_objects [get_bd_intf_pins audio/s_axi]]
validate_bd_design
save_bd_design
set bd [get_files ea_system.bd]
set_property synth_checkpoint_mode None $bd
generate_target all $bd
add_files [make_wrapper -files $bd -top]
set_property top ea_system_wrapper [current_fileset]
add_files -fileset constrs_1 [list examples/zybo/board.xdc examples/loopback/r$rate.xdc]
synth_design -top ea_system_wrapper -part xc7z020clg400-1
opt_design
set_clock_uncertainty -setup 0.550 [get_clocks]
place_design
phys_opt_design
set_clock_uncertainty -hold 0.215 [get_clocks]
route_design
set_clock_uncertainty -setup 0 [get_clocks]
set_clock_uncertainty -hold 0 [get_clocks]
report_timing_summary -report_unconstrained -file $out/timing.rpt
report_timing -delay_type min_max -to [get_ports {tx_lrclk rx_lrclk tx_sdata}] -max_paths 8 -file $out/tx.rpt
report_timing -delay_type min_max -max_paths 4 -from [get_ports rx_sdata] -file $out/rx.rpt
report_utilization -file $out/util.rpt
report_cdc -details -file $out/cdc.rpt
report_bus_skew -file $out/skew.rpt
report_route_status -file $out/route.rpt
report_clocks -file $out/clocks.rpt
report_drc -file $out/drc.rpt
write_checkpoint -force $out/route.dcp
foreach check {max min} {
 set required [expr {$check eq "max" ? 0.5 : 0.2}]
 set slack [get_property SLACK [get_timing_paths -delay_type $check -max_paths 1]]
 if {$slack < $required} {error "Audio $check slack $slack below $required"}
}
foreach report {cdc skew} {
 set fd [open $out/$report.rpt]
 set report_text [read $fd]
 close $fd
 if {[regexp {VIOLATED|CDC-[0-9]+\s+Critical|No bus skew constraints} $report_text]} {
   error "Audio report failed: $report"
 }
}
write_bitstream -force $out/ea_system_wrapper.bit
write_hw_platform -fixed -force -file $out/audio.xsa
puts "EA_BOARD_OK"
