# Stereo I²S master and PCM stream interfaces

**English** · [简体中文](product-guide.zh-CN.md)

## Architecture and selection

EmbeddedAudioIP 1.2.0 plays and captures stereo audio simultaneously on Zynq-7000. Each time the transmitter consumes a PCM frame, it submits the original data to the monitor path. Speaker volume changes leave the monitor signal intact. During an underrun the serializer inserts silence without adding a monitor sample.

![Solid arrows carry samples. Dashed arrows show control.](figures/audio-overview.svg)

**Synthesis parameters**

| Parameter | Configuration |
|---|---|
| RATE | 8, 12, 16, 24, 32, 48 or 96 kHz. Enter the value in Hz |
| BITS / SLOT | Word/slot widths of 16/16, 16/32 or 24/32 bits |
| DEPTH | TX uses powers of two from 16 to 1024 frames, default 32. RX_DEPTH and MON_DEPTH inherit TX at 0 or select their own sizes |
| ENABLE_TX, ENABLE_RX, ENABLE_MONITOR | Each accepts 0 or 1. All default to 1. Monitoring requires playback |

Both directions share one sample rate. The application supplies DMA, rate conversion and OS drivers. The design excludes the 44.1 kHz family.

<!-- pagebreak -->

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

<!-- pagebreak -->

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

<!-- pagebreak -->

## Stream interfaces and capacity

**User interfaces and connections**

| Interface | Direction and function |
|---|---|
| s_axis_pcm_tx | 48-bit input. TREADY requires TX enabled and free space |
| m_axis_pcm_rx | 48-bit output. One beat per queued capture frame |
| m_axis_pcm_monitor | 48-bit output. Consumed PCM before gain and mute |
| sample_ce | One aclk pulse per serial frame notification |
| s_axi, irq, errors | 32-bit AXI4-Lite, level IRQ and four sticky fault outputs |

All streams sample on rising edges of `aclk`. A frame transfers when TVALID and TREADY are both high. The sender holds data and valid until transfer. Disable unused outputs at synthesis or tie their TREADY high. Prepare the first frame before enabling TX. Waiting for `sample_ce` to begin supply can starve the transmitter.

**Stereo packing example**

| Left | Right | 48-bit TDATA |
|---|---|---|
| +1 | −1 | `0xFFFFFF000001` |

Each channel uses 24-bit two’s complement, left in the low half and right in the high half. Align 16-bit samples to the top of each channel and pad the low eight bits with zeros. There is no TLAST, TKEEP or TSTRB. The monitor retains the original precision even with 16-bit serial output.

All three queues run on `aclk`. A full queue can accept a new frame on the cycle its head retires. With a stalled sink, continuous input at 48 kHz fills 32 free entries in about 667 µs. Capture and monitor queues cannot stop the serial clock. Each drops and counts the incoming frame when full without a simultaneous read. The system must handle persistent rate drift between independent sources.

<!-- pagebreak -->

## Clocks, resets and constraints

**CLOCK_SOURCE and audio_ref_clk**

| Value | Input | Audio master clock |
|---|---|---|
| 0 | 12.288 MHz | Direct external clock. The system detects clock loss and asserts reset |
| 1 | 100 MHz | Two PLLs generate 48 MHz and then 12.288 MHz |
| 2 | 100 MHz | A fractional MMCM generates 12.288 MHz |

The 1.2.0 manifest, RTL and Zybo example default to 1. The reference `aclk` is 100 MHz. Hold `aresetn` low until the reference stabilizes, then release synchronously to the control clock. A synchronized lock indication enables the master clock divider. The data path releases reset synchronously in each domain. Software reset discards queued and in-flight data.

### I²S timing

The FPGA drives `mclk_out`, `bclk` and two in-phase word clocks. BCLK equals 2 × RATE × SLOT. At 48 kHz with 32-bit slots it runs at 3.072 MHz. Low LRCLK selects the left channel. The next MSB follows a word-clock transition by one bit. Update `tx_sdata` on falling edges and sample `rx_sdata` on rising edges.

### Clock domain crossings

Three mailboxes carry 64 bits of playback data and gain, 50 bits of consumption feedback and 48 bits of capture data. Each permits one word in flight. Request and acknowledgement each pass through two synchronizer stages. The sender holds all bits until the receiver consumes the word and acknowledges it. Mute and stop streaming before changing independently synchronized mode bits.

Load `ip/constraints/ea_cdc.xdc` at the top level. Adapt hierarchy, ports and clock names per instance. Divide the first generated clock by 12288000 ÷ (2 × RATE × SLOT). Verify the 8 ns maximum data delay and 5.5 ns bus skew constraints on all three mailboxes. Avoid blanket timing exceptions. Recalculate pin delays after changing boards and review routed timing and CDC reports.

<!-- pagebreak -->

## Registers and snapshots

Map `s_axi` into 4 KiB. Addresses below are byte offsets. Undefined reads and writes to read-only addresses return SLVERR. Write address and data may arrive separately. A write commits after both arrive.

**Control and status registers**

| Offset | R/W | Function |
|---|---|---|
| 0x00, 0x04 | R | ID 0x45414950 and ABI 0x00010000 |
| 0x08, 0x0C | R | Hardware build word and capabilities. Low three bits indicate TX, RX and monitor |
| 0x10 | RW | Bits 0–5 enable TX, RX, DAC mute, external output, gain ramp and serial loopback. Bit 6 enables protection. Bit 7 resets the data path |
| 0x14 | R | Bit 0 indicates control-domain readiness. Bit 1 reads codec_muten |
| 0x18, 0x1C | R | FORMAT bits 15–8 give slot width and the low byte gives word width. RATE is in Hz |
| 0x30 | RW | DAC gain. Zero mutes and 32768 selects unity. Effective gain saturates at unity |
| 0x40, 0x44 | R | Live TX and RX occupancy in frames |
| 0x50, 0x54 | RW | Write one to clear a fault. Set an enable bit to unmask the corresponding interrupt |
| 0x60, 0x68 | RW, R | A full SNAP write saves counters, peaks and sequence. EPOCH increments when the data path becomes ready |
| 0x70 to 0xBF | R | Ten 64-bit snapshot values, low word first, eight bytes apart |
| 0xC0, 0xC4 | R | Running absolute peaks for left and right RX transfers |

In order, the ten values count physical frames, playback, capture enqueues, TX underruns, RX overruns, monitor drops, transport faults, TX accepts and RX deliveries, followed by the longest underrun streak.

Serialize `ea_snapshot` calls. Compute unsigned differences of cumulative counts only across successful snapshots with identical EPOCH. Differences of running peaks or maximum streaks do not yield window maxima. Clearing interrupts preserves counters.

<!-- pagebreak -->

## Bring-up and diagnostics

1. Check both ZIP digests. Add the extracted `ip_repo` to Vivado 2025.2.1 and instantiate `ArthurPanFPGA:audio:embedded_audio_ip:1.0`, coreRevision 5. Recreate older instances and review connections. Wire the interfaces above and allocate a dedicated address range.
2. Call `ea_configure` using `ea.h` from `Audio/Lib` and the assigned base address. For −1 check ID, ABI, sample rate and word width. For −2 check clocks and reset. Read FORMAT separately for slot width.
3. Keep hardware mute asserted. Prepare nonzero PCM, enable TX, RX and digital loopback and drain both output streams. Across two snapshots playback and capture should advance without new errors. Stop streaming and disable loopback.
4. On Zybo Z7-20, configure the SSM2603 via XIicPs at 7-bit address 0x1A. Use `ssm_zybo_PrepareLine` for line loopback. A successful write confirms bus transfer only. Set gain to zero, unmute the codec, set EA_ALLOW_OUTPUT and EA_RAMP, then raise gain gradually. A step of up to 64 per frame gives a full-scale ramp of about 10.67 ms at 48 kHz.
5. On shutdown reduce gain, revoke output permission and mute the codec. On faults revoke permission first. Low `codec_muten` holds hardware mute.

**Fault bits and recovery**

| Flag | Symptom | Action |
|---|---|---|
| Bit 0 | TX inserts silence | Check TVALID, the first frame and supply gaps |
| Bit 1 | RX overflow | Check TREADY and FIFO levels. Drain RX faster |
| Bit 2 | Monitor drops | Remove stalls or disable an unused monitor |
| Bit 3 | Frame at busy mailbox | Stop streams. Check clocks and synchronizers, then reset and restart the data path |

Record flags and counters before clearing. A new fault wins over a simultaneous clear. Check counter deltas again before restoring output.

<!-- pagebreak -->

## Held-sample front end

Use `ip/adapters/ea_held_pcm.sv` for a source that holds signed 16-bit samples between changes. Derive the 100 MHz clock and 48 kHz `frame_ce` from the same source. Latch `pcm` on each pulse and add a FIFO for AXI backpressure. Standard streaming sources can drive TX directly.

- Time-weighted integration at 192 kHz precedes a 191-tap linear-phase FIR decimator. Output is 48 kHz stereo with the left 24 bits in the low half. Gain of 3125/4096 leaves about 2.35 dB of headroom. The output includes a roughly 3.73 Hz DC blocker and saturation.
- SciPy `firwin(191, 23000, fs=192000, window=('kaiser', 8))` supplies the coefficients, quantized at 2¹⁸ with a center-tap correction. A 131072-point calculation for the FIR alone gives less than 0.001 dB deviation through 20 kHz and a stopband peak below −80 dB from 26 to 96 kHz. Integration, high-pass filtering, analog circuitry and the source affect the full response.
- `START_GUARD` defaults off. Enabling it buffers 128 frames (2.67 ms). At startup or after 256 silent frames it waits for 100 nonzero frames. Eight consecutive zero frames reset qualification. Both channels open together. Very short isolated sounds after silence may disappear.

**Held-sample simulation checks**

| Stimulus | Expected observation |
|---|---|
| Frame enable | Pulse once per 2083, 2083 and 2084 input cycles in sequence |
| Left input active for 72 frames only | With START_GUARD enabled, the isolated onset remains silent |
| Left input at 1 kHz, amplitude 16000 | Output half peak-to-peak lies between 3050000 and 3200000 codes |
| Same amplitude at 30 kHz | Output half peak-to-peak stays at or below 12000 codes |

Run `python3 tools/check.py`. The `tb_held` bench also checks right-channel isolation and reset. The expected marker is HELD_PASS. These limits apply to this digital test stimulus only.

<!-- pagebreak -->

## Optional audio paths in 1.2.0

**Shared HDMI sample reference**

For a shared 48 kHz source, use the monitor PCM directly. Feed sample_ce to ea_evip_ref.sv and enable it during healthy transport. Four plausible intervals qualify the reference. Timeout revokes validity and latches lost. Do not derive the reference from data handshakes.

**Independent source to 48 kHz**

Import ea_asrc48.sv and its initialization table from ip/adapters. Select IN_HZ at build time for 32, 44.1, 48, 88.2, 96, 176.4 or 192 kHz. Use TRACK=1 for continuous live sources and TRACK=0 for files with backpressure. Cross asynchronous inputs through a CDC FIFO first. Mute and reset on source changes. See docs/asrc.md in the hardware archive for wiring and limits.

**1.2.0 board check** · J5 to J7 at 44.1 to 48 kHz played and captured 240,000 frames per case at 0 and ±1000 ppm without transport errors. Reference timeout and early edges passed. Initial generic startup distorted the left channel. Both pre-bias runs and a warm generic retry passed. Cold-start cause remains open. J6 coverage is driver-only.

<!-- pagebreak -->

## Verification and delivery

**1.1.0 loopback** · At 48 kHz with 32-bit slots, 70 windows totaled 10,296,000 frames in each direction without transport errors.

**1.0.1 standalone results**

| Test category | Result and scope |
|---|---|
| Tests | 56 XSim cases including 10,201 volume pairs. Driver tests, local safety induction and a 12-step FIFO check passed |
| Routed | 48 kHz, 24/32 bits, TX depth 32. 2,334 LUTs, 4,357 FFs, 0 BRAM, 4 DSPs. Setup +0.675 ns, hold +0.222 ns |
| Silent | J5 to J7 after warm-up on three power cycles. Maximum adjacent step 0.03406% FS over 3,180 writes |
| Tone | 250 Hz at −10 dBFS, 95% to 100% and back. Median 3 kHz high-pass peaks at or below −73.83 dBFS in both channels on all three runs |

A 23-frame gap can trigger early attenuation. Maintain supply and check CDC, timing and pins. Use external instruments for switch-on transients and headphone loads.

### Create a local delivery

Use FPGAFlow 2.0.1, Python 3.15, the docs extra, Vivado XSim, GCC and Yosys in the independent checkout. Review the acceptance scope and release plan. Replace ID and DIR with the plan identifier and delivery directory.

```sh
fpga-flow ip acceptance plan
fpga-flow release-plan --version 1.2.0
fpga-flow release-run --plan-id ID
fpga-flow ip delivery verify DIR
fpga-flow ip acceptance audit
```

Local delivery includes hardware and driver packages, both standalone PDFs, contracts and acceptance records. Schedule system implementation, board tests and analog measurements separately.
