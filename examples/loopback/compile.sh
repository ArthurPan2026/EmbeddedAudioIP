set -eu
src=examples/loopback/test.c
if [ "${1:-}" = managed ]; then src=examples/loopback/managed.c; shift; fi
d=build/ea101/final
if [ "${1:-}" = short ]; then
  d=build/ea120
  shift
  set -- -DSHORT "$@"
fi
b=$PWD/build/vitis-final/ea_platform/export/ea_platform/sw/audio_bsp
/tools/AMDDesignTools/2025.2.1/Vitis/gnu/aarch32/lin/gcc-arm-none-eabi/bin/arm-none-eabi-gcc -DSDT -mcpu=cortex-a9 -mfpu=vfpv3 -mfloat-abi=hard -specs=$b/Xilinx.spec -I$b/include -Isoftware -O2 -Wall -Wextra "$@" "$src" software/ssm2603.c -T build/vitis-final/audio_demo/src/lscript.ld -L$b/lib -Wl,--start-group,-lxilstandalone,-lxiltimer,-lxil,-lm,-lgcc,-lc -Wl,--end-group -o $d/test.elf
