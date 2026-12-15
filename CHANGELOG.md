# Changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

## 0.3.0

The Vivado identifier is now `ArthurPanFPGA:audio:embedded_audio_ip:1.0`. Recreate old instances and review clock, reset, AXI and I²S connections. The register ABI remains `0x00010000`. Added a machine-readable integration manifest and standalone Vivado XSim regression for 21 serial formats, AXI4-Lite and held PCM.

## 0.2.0 (2026-12-14)

- Added `ea_held_pcm` with weighted integration, a 191-tap FIR decimator, DC blocking, saturation and optional stereo startup buffering.
- Add `ip/adapters/ea_held_pcm.sv` separately from the Vivado ZIP when needed. VLNV, coreRevision and registers are unchanged.
- Added [front-end validation results](docs/validation.md).

## 0.1.0

- Added full-duplex Verilog/SystemVerilog I²S, PCM monitoring and AXI4-Lite statistics.
- Packaged the IP, Zybo Z7-20 example and SSM2603 driver. Added host and JTAG checks and calibrated windows with the global timer.
