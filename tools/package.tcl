set dest [file normalize build/ip_repo/ArthurPanFPGA/embedded_audio_ip]
if {[llength $argv]} {set dest [file normalize [lindex $argv 0]]}
create_project -force pack build/pack -part xc7z020clg400-1
set_property target_language Verilog [current_project]
add_files [glob ip/hdl/*]
set_property top embedded_audio_ip [current_fileset]
update_compile_order -fileset sources_1
ipx::package_project -root_dir $dest -vendor ArthurPanFPGA -library audio -taxonomy /Audio -import_files -force
set core [ipx::current_core]
set_property -dict {name embedded_audio_ip display_name EmbeddedAudioIP vendor_display_name ArthurPanFPGA version 1.0 core_revision 2 description {Stereo I2S with protected PCM playback and metering}} $core
foreach name {RX_DEPTH MON_DEPTH} {
 set p [ipx::get_user_parameters $name -of_objects $core]
 set_property value_validation_type list $p
 set_property value_validation_list {0 16 32 64 128 256 512 1024} $p
}
foreach {name choices} {CLOCK_SOURCE {0 1 2} RATE {8000 12000 16000 24000 32000 48000 96000} BITS {16 24} SLOT {16 32} DEPTH {16 32 64 128 256 512 1024} ENABLE_TX {0 1} ENABLE_RX {0 1} ENABLE_MONITOR {0 1}} {
 set p [ipx::get_user_parameters $name -of_objects $core]
 set_property value_validation_type list $p
 set_property value_validation_list $choices $p
}
foreach bus {s_axi s_axis_pcm_tx m_axis_pcm_rx m_axis_pcm_monitor} {
 if {![llength [ipx::get_bus_interfaces $bus -of_objects $core]]} {error "missing bus $bus"}
 ipx::associate_bus_interfaces -busif $bus -clock aclk $core
}
ipx::create_xgui_files $core
ipx::update_checksums $core
ipx::check_integrity $core
ipx::save_core $core
puts "EA_PACKAGE_OK"
close_project
