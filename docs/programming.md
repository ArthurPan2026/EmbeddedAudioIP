# Registers and drivers

**English** · [简体中文](programming.zh-CN.md)

See the [contract](../contracts/register-map.json), [C header](../software/ea_regs.h) and [RTL definitions](../ip/hdl/ea_regs.vh). AXI4-Lite uses 32-bit data and byte offsets. Undefined addresses and writes to read-only registers return SLVERR.

| Offset | Access | Meaning |
|---|---|---|
| 0x00 / 04 / 08 / 0C | R | ID 0x45414950, ABI, build and capabilities. CAPS bits 0 to 2 indicate TX, RX and monitor |
| 0x10 | RW | CONTROL bits 0 TX, 1 RX, 2 DAC mute, 3 allow external output, 4 ramp, 5 digital loopback, 7 datapath reset |
| 0x14 | R | Bit 0 control domain out of reset, bit 1 codec_muten. Verify external reference frequency independently |
| 0x18 / 1C | R | FORMAT high byte slot width, low byte valid bits. RATE in Hz. Both fixed at synthesis |
| 0x30 | RW | DAC Q1.15, 0 silent, clamped at unity 32768. Ramp step at most 64 per frame, full scale in about 10.67 ms at 48 kHz |
| 0x40 / 44 | R | TX and RX FIFO occupancy in stereo frames |
| 0x50 / 54 | RW | IRQ_STATUS write one to clear, IRQ_ENABLE one to pass. Bits 0 TX starvation, 1 RX full, 2 monitor full, 3 crossing fault |
| 0x60 / 68 | RW / R | Full-word SNAP write latches counters, peaks and sequence. EPOCH increments on return to ready |
| 0x70 to 0xBF | R | Ten 64-bit values, low word first, stride 8 bytes |
| 0xC0 / C4 | R | Absolute left and right peaks at RX output handshakes. Each 24-bit peak covers the period since reset |

In address order the counters cover physical frames, consumed TX, queued RX, TX underflow, RX overflow, dropped monitor frames, crossing faults, accepted AXIS TX, delivered AXIS RX and longest underflow run. AXI reset clears maxima. Never subtract peaks. Clearing IRQ preserves statistics. Stop and reinitialize on persistent crossing faults.

## Bring-up

1. Construct `AudioIP` as in [main.c](../examples/zybo/main.c). The reference uses 0x43C00000. Use the base assigned by Vivado in your own design. `ea_configure` checks ID, ABI, rate and width and bounds the wait after reset. Check slot width separately if required.
2. Keep hardware mute asserted. Start the required streams with TX data available. Test PL serial loopback independently and disable it afterward.
3. Initialize XIicPs and `ea_bus`. Call `ssm_init` with 0, EA_LINE or EA_MIC. It resets, powers and mutes the device, sets gain, routing, word length and rate, waits about 100 ms for VMID, activates the interface and powers the output. Keep DAC muted until stable. Successful I²C writes provide no register readback.
4. Set gain to zero, unmute the codec digitally, assert EA_ALLOW_OUTPUT and EA_RAMP and raise gain. Lower gain before hardware and codec mute at shutdown. Clear EA_ALLOW_OUTPUT first on error.
5. Serialize `ea_snapshot` calls across tasks. Check status and matching epochs before subtracting uint64_t counters. SNAP replaces the entire snapshot. Live reads represent a different instant.

The [generic driver](../software/ea.h) is codec independent. The [SSM2603 driver](../software/ssm2603.c) needs write and delay callbacks. The [Zynq adapter](../software/ea_zynq.h) bounds idle polling. The BSP controls transfer timeouts.
