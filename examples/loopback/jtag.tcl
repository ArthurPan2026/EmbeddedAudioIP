connect -url tcp:127.0.0.1:3121
set cable [lindex $argv 0]
if {![regexp {^[A-Za-z0-9]+$} $cable]} {error "select an explicit cable serial"}
targets -set -filter "name =~ \"APU*\" && jtag_cable_serial == \"$cable\""
rst -system
after 1000
targets -set -filter "name =~ \"xc7z020*\" && jtag_cable_serial == \"$cable\""
set dir build/ea101/final
if {[info exists ::env(EA_SHORT)] && $::env(EA_SHORT) eq "1"} {set dir build/ea120}
set dest $dir/[lindex $argv 1]
fpga $dir/r[lindex $argv 2]/ea_system_wrapper.bit
targets -set -filter "name =~ \"APU*\" && jtag_cable_serial == \"$cable\""
source build/vitis-final/ea_platform/hw/sdt/ps7_init.tcl
ps7_init
ps7_post_config
targets -set -filter "name =~ \"ARM Cortex-A9*#0\" && jtag_cable_serial == \"$cable\""
rst -processor
dow $dest/test.elf
con
puts "EA_JTAG_RUNNING"
flush stdout
for {set i 0} {$i<1200} {incr i} {
 after 500
 if {[file exists $dest/words]} {
  set fd [open $dest/words r]
  set n [string trim [read $fd]]
  close $fd
  if {$n > 0 && $n < 64000000} {
   stop
   mrd -bin -file $dest/pcm.bin 0x10000000 $n
   puts "DUMPED $n"
  }
  break
 }
}
disconnect
exit
