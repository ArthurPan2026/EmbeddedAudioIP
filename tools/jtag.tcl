connect -url tcp:127.0.0.1:3121
set cable [lindex $argv 0]
if {![regexp {^[A-Za-z0-9]+$} $cable]} {error "select an explicit cable serial"}
targets -set -filter "name =~ \"APU*\" && jtag_cable_serial == \"$cable\""
rst -system
after 1000
targets -set -filter "name =~ \"xc7z020*\" && jtag_cable_serial == \"$cable\""
fpga build/zybo/ea_system_wrapper.bit
targets -set -filter "name =~ \"APU*\" && jtag_cable_serial == \"$cable\""
source build/vitis-final/ea_platform/hw/sdt/ps7_init.tcl
ps7_init
ps7_post_config
targets -set -filter "name =~ \"ARM Cortex-A9*#0\" && jtag_cable_serial == \"$cable\""
rst -processor
dow build/vitis-final/audio_demo/build/audio_demo.elf
con
puts "EA_JTAG_RUNNING"
disconnect
exit
