# Registers and drivers

**English** · [简体中文](programming.zh-CN.md)

Use `ssm_zybo_PrepareLine` for 48 kHz, 24-bit Zybo Z7 line loopback. Hold external mute through headphone pre-bias and ADC activation. Unmute after prefill. J6 microphone coverage is driver-only. Do not connect J5 directly to J6.

## Managed headphone output

Version 1.2.0 preserves the ABI and legacy playback controls. Use the new API with BUILD 0x00010001 and CAPS bit 3. Pair the hardware with the matching driver. Older binaries may check BUILD strictly.

| Offset | Access | Function |
|---|---|---|
| 0xE0 | RW | OUT_CFG. Full word with TX off. Bit 0 enables management, bit 1 forces a slow ramp and bits 5 to 2 set the opening delay from 0 to 15 ms |
| 0xE4 | W | OUT_CMD. Bits 9 to 2 carry a tag. Low two bits select 1 open, 2 hold or 3 close. Write all bytes with reserved bits clear |
| 0xE8 | R | OUT_STATUS. Bits 15 to 8 give the completed tag. Bits 6 to 3 give permit, closed, drained and busy. Low three bits give the phase |
| 0xEC | R | OUT_FAULT. 1 indicates transport failure, 2 a frame timeout. Stop managed TX or reset and explicitly rearm |

Phases 0 through 7 mean closed, priming, opening delay, play, drain, settling, hold and fault. Serialize requests. Duplicate tags and illegal commands return SLVERR.

1. Configure the codec while muted. The optional Zybo profile in ssm2603_zybo.h includes bias settling and a muted warm-up. Software owns I²C and PL drives P18.
2. Call ea_start_managed and keep supplying PCM. Set gain, submit EA_OPEN with ea_request and check the tag and EPOCH with ea_poll. Opening acknowledges the start of the ramp. Small changes take 256 frames. Changes above 16384 units or forced slow ramps take 512 frames. At 48 kHz these take 5.33 and 10.67 ms.
3. EA_HOLD preserves an open pin. EA_CLOSE requires zero gain and two complete valid zero-gain frames before pulling the pin low for at least 10 ms. For source replacement also drain queued old content at an explicit boundary. Feed PCM until completion before stopping clocks. Budget at least 40 ms at 48 kHz.
4. Faults and reset may interrupt a ramp. Clock supervision needs a running aclk. Digital completion cannot measure switch-on before PL configuration or the actual headphone load. Use independent instrumentation for those measurements.

## Protected playback and metering

Set CONTROL bit 6 (EA_SAFE) with TX. Raw mode retains direct controls. Mute and reset the data path before changing modes or replacing a stream. The gain multiplier rounds to nearest, ties to even. Unity preserves input precision. A 16-bit slot sends the top 16 bits.

| Offset | Access | Meaning |
|---|---|---|
| 0x34 | RW | CEILING caps target gain. Default 32768, 20675 for about −4 dB, 16423 for about −6 dB |
| 0x38 | R | GUARD low 16 bits show gain. Bits 16, 17 and 18 mean filled, low watermark latched and settled silence |
| 0x3C | R | Playback queue capacity in stereo frames |
| 0xC8 / 0xCC | R | Complete blocks and frames with either channel at a 24-bit rail since data path reset |
| 0xD0 / 0xD4 | R | Floor of mean square of the signed upper 16 bits, left and right, last complete block |
| 0xD8 / 0xDC | R | Left and right absolute 24-bit peaks from the same block |

1. Check BUILD for 0x00010001. Call ea_start_safe and feed zeros while muted. Playback begins at 75% fill. Unmute the codec, call ea_soft_mute(ip,0) and wait for target gain before sending content.
2. Normal fades step by up to 64 per frame. At half full an accelerated fade uses the remaining reserve. After silence, returning data refill the queue before consumption resumes. Missing slots still count. Depths of 128 or more infer block RAM.
3. Call ea_soft_mute(ip,1) before switching. Keep feeding PCM until ea_quiet succeeds, then mute the codec and disable TX. Bound the wait and check clocks. Pad short clips with leading and trailing zeros. Hard reset and direct TX disable bypass the fade.
4. ea_meter_read covers 1024 consumed pre-gain frames. Divide the square root of mean square by 32768 for normalized RMS. Rail counts do not measure analog clipping. The gain ceiling cannot detect arbitrary intersample peaks.

## Register reference

See the [contract](../contracts/register-map.json), [C header](../software/ea_regs.h) and [RTL definitions](../ip/hdl/ea_regs.vh). AXI4-Lite uses 32-bit data and byte offsets. Undefined addresses and writes to read-only registers return SLVERR.

| Offset | Access | Meaning |
|---|---|---|
| 0x00 / 04 / 08 / 0C | R | ID 0x45414950, ABI, build and capabilities. CAPS bits 0 to 2 indicate TX, RX and monitor |
| 0x10 | RW | CONTROL bits 0 TX, 1 RX, 2 DAC mute, 3 allow external output, 4 ramp, 5 digital loopback, 6 protected playback, 7 datapath reset |
| 0x14 | R | Bit 0 control domain out of reset, bit 1 codec_muten. Verify external reference frequency independently |
| 0x18 / 1C | R | FORMAT high byte slot width, low byte valid bits. RATE in Hz. Both fixed at synthesis |
| 0x30 | RW | DAC Q1.15, 0 silent, clamped at unity 32768. Normal ramp step at most 64 per frame, full scale in about 10.67 ms at 48 kHz |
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
