# EmbeddedAudioIP

**English** · [简体中文](README.zh-CN.md)

A full-duplex stereo I²S master for Zynq-7000. Connect AXI4-Stream PCM to an external codec and feed the original samples consumed by the transmitter to HDMI or a signal analyzer. Read queue levels, losses, peaks and clock-domain status over AXI4-Lite.

[0.2.0](CHANGELOG.md) adds an optional front end for held samples. The stand-alone 0.1.0 reference uses a Zybo Z7-20 and SSM2603 at 48 kHz with 24-bit words in 32-bit slots.

![Playback, capture and monitor paths](docs/figures/audio-overview.svg)

*Fig. 1. Solid arrows carry samples. The monitor returns consumed PCM before DAC gain and mute. Dashed arrows show control.* [Draw.io source](docs/figures/audio-overview.drawio)

**Source and releases**　[v0.3.0](https://github.com/ArthurPan2026/EmbeddedAudioIP/releases/tag/v0.3.0) uses `ArthurPanFPGA:audio:embedded_audio_ip:1.0`. Versions through 0.2.0 use the previous vendor. Recreate instances and review wiring when migrating. Use Vivado directly or the optional [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) catalog.

```sh
fpga-flow ip add EmbeddedAudioIP@0.3.0
fpga-flow ip validate
fpga-flow ip generate
```

## Interface and limits

| Item | Supported configurations |
|---|---|
| Vivado IP | `ArthurPanFPGA:audio:embedded_audio_ip:1.0`, coreRevision 1, ABI 0x00010000 |
| Ports | Three 48-bit AXI4-Stream ports, 32-bit AXI4-Lite, 4 KiB, level IRQ, separate TX/RX LRCLK and shared BCLK |
| Format | Signed stereo, left in low bits. I²S one-bit delay, transmit on falling edges and sample on rising edges. Word/slot widths of 16/16, 16/32 and 24/32 |
| Rates | Select 8, 12, 16, 24, 32, 48 or 96 kHz at synthesis. RTL tests cover all 21 combinations. Board constraints target 48 kHz and 32-bit slots |
| Clocks | External 12.288 MHz or 100 MHz through two PLLs (Zybo default) or one MMCM |
| Queues | 16 to 1024 frames each, power of two. TX inserts silence on underflow. Full RX and monitor queues discard new frames and count losses |
| Control | Hardware mute, independent DAC gain and ramp, serial loopback, 64-bit counters, snapshots, interrupt masks and write-one-to-clear flags |
| Software | C driver, XIicPs adapter, SSM2603 playback, line and mic inputs, volume and mute |
| Scope | One synchronous rate with FPGA-generated serial clocks. No asynchronous rate converter, DMA, 44.1 kHz family or Linux sound driver |

## Optional held-sample front end

Use `ip/adapters/ea_held_pcm.sv` for a source that holds signed 16-bit samples between changes. Derive the 100 MHz clock and 48 kHz `frame_ce` from the same source. Latch `pcm` on each pulse and add a FIFO for AXI backpressure. Standard streaming sources can drive TX directly.

- Time-weighted integration at 192 kHz precedes a 191-tap linear-phase FIR decimator. Output is 48 kHz stereo with the left 24 bits in the low half. Gain of 3125/4096 leaves about 2.35 dB of headroom. The output includes a roughly 3.73 Hz DC blocker and saturation.
- SciPy `firwin(191, 23000, fs=192000, window=('kaiser', 8))` supplies the coefficients, quantized at 2¹⁸ with a center-tap correction. A 131072-point calculation for the FIR alone gives less than 0.001 dB deviation through 20 kHz and a stopband peak below −80 dB from 26 to 96 kHz. Integration, high-pass filtering, analog circuitry and the source affect the full response.
- `START_GUARD` defaults off. Enabling it buffers 128 frames (2.67 ms). At startup or after 256 silent frames it waits for 100 nonzero frames. Eight consecutive zero frames reset qualification. Both channels open together. Very short isolated sounds after silence may disappear.
- `python3 tools/check.py` runs `tb_held` for unilateral pulses, channel isolation, 1 kHz passband, 30 kHz rejection and reset.

## Reference results

Vivado 2025.2.1, xc7z020clg400-1. Figures include the PS interface, AXI interconnect and two-tone generator. See [validation](docs/validation.md) for test coverage.

| Check | Stand-alone reference |
|---|---|
| Routed timing | WNS +1.313 ns, WHS +0.224 ns, TNS and THS 0, minimum bus skew slack +4.178 ns |
| Resources | 1241 LUT, 2443 registers, 0 BRAM, 2 DSP, 2 PLL, 4 BUFG |
| CDC and DRC | 0 critical crossings, 1 CDC-6, 114 CDC-15, 0 DRC errors, 8 DSP pipeline advisories |
| Host and simulation | 21 serial configurations, AXI4-Lite, C codec tests, bounded FIFO checks and codec CBMC passed |
| JTAG digital loopback | 96001 frames in 2 s, peaks 524288 and 262144, zero errors |
| JTAG codec | SSM2603 initialized, 480000 frames in each direction in 10 s, zero errors, muted at exit |
| Outstanding | No J5 to J7 loopback. Analog SNR, distortion, crosstalk, latency, pin jitter and long-term drift remain unmeasured |

## Quick start

Run from the repository root with Python 3, Vivado XSim, GCC and Yosys. Hardware builds require Vivado 2025.2.1 and Digilent Zybo Z7-20 board files 1.2. **Lower the volume before running the board test.** It resets the board over JTAG and plays two tones briefly on J5.

```sh
python3 tools/check.py
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
python3 tools/board.py <usb-serial>
```

Use the USB serial number without the JTAG channel suffix. Look for `EA_JTAG_PASS`. To build just the IP packages, run `fpga-flow --project fpga-project.toml build --stage release --with-deps` for two ZIPs and SHA256SUMS.

## Documentation

[Integration and clocks](docs/integration.md) · [Registers and drivers](docs/programming.md) · [Validation](docs/validation.md) · [Changelog](CHANGELOG.md) · [Licenses](LICENSES/)
