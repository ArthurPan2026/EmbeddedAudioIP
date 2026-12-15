# Changelog

**English** · [简体中文](CHANGELOG.zh-CN.md)

## 0.2.0 (2026-12-14)

- Added `ea_held_pcm` with weighted integration, a 191-tap FIR decimator, DC blocking, saturation and optional stereo startup buffering.
- Add `ip/adapters/ea_held_pcm.sv` separately from the Vivado ZIP when needed. VLNV, coreRevision and registers are unchanged.
- Added [front-end and GBA board results](docs/validation.md).

## 0.1.0

- Added full-duplex Verilog/SystemVerilog I²S, PCM monitoring and AXI4-Lite statistics.
- Packaged the IP, Zybo Z7-20 example and SSM2603 driver. Added host and JTAG checks and calibrated windows with the global timer.
- Tested GBA-Zynq7020 over JTAG with 48 kHz, 16-bit playback and four HDMI modes. See [coverage](docs/validation.md).
