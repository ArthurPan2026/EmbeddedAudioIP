# Stereo I²S master and PCM stream interfaces

**English** · [简体中文](product-guide.zh-CN.md)

## Architecture and selection

EmbeddedAudioIP 0.3.0 plays and captures stereo audio simultaneously on Zynq-7000. Each time the transmitter consumes a PCM frame, it submits the original data to the monitor path. Speaker volume changes leave the monitor signal intact. During an underrun the serializer inserts silence without adding a monitor sample.

![Solid arrows carry samples. Dashed arrows show control.](figures/audio-overview.svg)

**Synthesis parameters**

| Parameter | Configuration |
|---|---|
| RATE | 8, 12, 16, 24, 32, 48 or 96 kHz. Enter the value in Hz |
| BITS / SLOT | Word/slot widths of 16/16, 16/32 or 24/32 bits |
| DEPTH | 16 to 1024 stereo frames per queue in powers of two. Default 32 |
| ENABLE_TX, ENABLE_RX, ENABLE_MONITOR | Each accepts 0 or 1. All default to 1. Monitoring requires playback |

Both directions share one sample rate. The application supplies DMA, rate conversion and OS drivers. The design excludes the 44.1 kHz family.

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

A fresh FPGAFlow catalog install selects 0. The RTL default and Zybo example use 1. The reference `aclk` is 100 MHz. Hold `aresetn` low until the reference stabilizes, then release synchronously to the control clock. A synchronized lock indication enables the master clock divider. The data path releases reset synchronously in each domain. Software reset discards queued and in-flight data.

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
| 0x10 | RW | Bits 0–5 enable TX, RX, DAC mute, external output, gain ramp and serial loopback. Bit 7 resets the data path |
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

1. Check both ZIP digests. Add the extracted `ip_repo` to Vivado 2025.2.1 and instantiate `ArthurPanFPGA:audio:embedded_audio_ip:1.0`, coreRevision 1. Recreate older instances and review connections. Wire the interfaces above and allocate a dedicated address range.
2. Call `ea_configure` using `ea.h` from `Audio/Lib` and the assigned base address. For −1 check ID, ABI, sample rate and word width. For −2 check clocks and reset. Read FORMAT separately for slot width.
3. Keep hardware mute asserted. Prepare nonzero PCM, enable TX, RX and digital loopback and drain both output streams. Across two snapshots playback and capture should advance without new errors. Stop streaming and disable loopback.
4. On Zybo Z7-20, configure the SSM2603 via XIicPs at 7-bit address 0x1A. Select line or microphone input in `ssm_init`. A successful write confirms bus transfer only. Set gain to zero, unmute the codec, set EA_ALLOW_OUTPUT and EA_RAMP, then raise gain gradually. A step of up to 64 per frame gives a full-scale ramp of about 10.67 ms at 48 kHz.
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

## Verification and delivery

**Standalone verification records**

| Version | Evidence |
|---|---|
| 0.3.0 | `python3 tools/check.py` checks 21 serial profiles, AXI4-Lite, the front end, codec C tests and a four-entry queue over 12 steps. Look for EA_CHECK_OK |
| 0.2.0 | An independent integer model compared 3000 front-end frames bit for bit. Pin-level simulations covered 24000 frames each at 16 and 24 bits |
| 0.1.0 | Reference system on xc7z020clg400-1, Vivado 2025.2.1, including the PS interface, AXI interconnect and tone generator. 1241 LUT, 2443 FF, 2 DSP, 0 BRAM. WNS +1.313 ns, WHS +0.224 ns, minimum bus skew slack +4.178 ns |
| 0.1.0 | Board loopback covered 96001 frames in 2 s. Codec mode covered 480000 frames per direction in 10 s. Neither window recorded faults |

The reference design retained one CDC-6 and 114 CDC-15 warnings. Review individual paths in each integration. Historical results do not qualify a new system. No analog cable connected J5 to J7. Analog distortion, crosstalk, end-to-end latency, jitter, power and long-term drift remain unmeasured.

### Create a local delivery

Use FPGAFlow 1.5, Python 3.15, the docs extra, Vivado XSim, GCC and Yosys in the independent checkout. Review the acceptance scope and release plan. Replace ID and DIR with the plan identifier and delivery directory.

```sh
fpga-flow ip acceptance plan
fpga-flow release-plan --version 0.3.0
fpga-flow release-run --plan-id ID
fpga-flow ip delivery verify DIR
fpga-flow ip acceptance audit
```

Local delivery includes hardware and driver packages, both standalone PDFs, contracts and acceptance records. Schedule system implementation, board tests and analog measurements separately.
