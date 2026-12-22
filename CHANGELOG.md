# Changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

## 1.2.0

Add `ssm_zybo_PrepareLine`, a short loopback fixture and microphone routing and failure checks. See the [validation record](docs/validation.md) for measurements and the initial distortion caveat.

Add an optional seven-rate to 48 kHz converter and an EVIP sample reference monitor. I²S ports, registers and native rates are unchanged.

## 1.1.0

The watchdog now registers its terminal count without moving the timeout edge. The meter uses a 41-bit accumulator for 1,024 signed 16-bit samples. Frame-based gain, mute sequencing, queue depths and the pre-gain monitor are unchanged.

Use the matching driver and regenerate the instance with coreRevision 4. The Vivado VLNV remains `ArthurPanFPGA:audio:embedded_audio_ip:1.0`. BUILD stays at `0x00010001`.

[Validation record](docs/validation.md)

## 1.0.1

**v1.0.1** adjusts gain on audio frame boundaries. Before muting the headphone pin, the controller confirms that two complete zero-gain frames have left the serializer. Use coreRevision 3 and the matching driver.

- Add OPEN, HOLD and CLOSE with tag and EPOCH checks, mute settling and fault lockout. Keep legacy controls and pre-gain monitoring.
- Add the Zybo SSM2603 muted warm-up profile, frame-level gain tests and measurements for supply gaps and volume changes. See [validation](docs/validation.md).

## 1.0.0

- Added optional protected startup, mute, watermarks and refill. Keep CONTROL bit 6 clear for direct control. Apply mode changes only after resetting the stream.
- Added a gain ceiling, nearest-even gain rounding and consumed-frame meters. Fractional gain output can differ from earlier truncation by one 24-bit LSB.
- Added independent RX and monitor depths, block RAM inference and a Zybo analog test bench. The manifest now defaults to the same dual PLL clock as RTL. Pin CLOCK_SOURCE explicitly when migrating.
- Retained ABI and VLNV. Rebuild the design with core revision 2 and the paired driver.

## 0.3.0

The Vivado identifier is now `ArthurPanFPGA:audio:embedded_audio_ip:1.0`. Recreate old instances and review clock, reset, AXI and I²S connections. The register ABI remains `0x00010000`. Added a machine-readable integration manifest and standalone Vivado XSim regression for 21 serial formats, AXI4-Lite and held PCM.

## 0.2.0 (2026-12-14)

- Added `ea_held_pcm` with weighted integration, a 191-tap FIR decimator, DC blocking, saturation and optional stereo startup buffering.
- Add `ip/adapters/ea_held_pcm.sv` separately from the Vivado ZIP when needed. VLNV, coreRevision and registers are unchanged.
- Added [front-end validation results](docs/validation.md).

## 0.1.0

- Added full-duplex Verilog/SystemVerilog I²S, PCM monitoring and AXI4-Lite statistics.
- Packaged the IP, Zybo Z7-20 example and SSM2603 driver. Added host and JTAG checks and calibrated windows with the global timer.
