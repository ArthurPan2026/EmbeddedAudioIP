# EmbeddedAudioIP

**English** · [简体中文](README.zh-CN.md)　|　[Product guide](docs/product-guide.md) · [Integration](docs/integration.md) · [Validation](docs/validation.md) · [Download v0.3.0](https://github.com/ArthurPan2026/EmbeddedAudioIP/releases/tag/v0.3.0)

**Full-duplex stereo I²S master for Zynq-7000.** Connect AXI4-Stream PCM to an external audio codec in programmable logic. A dedicated monitor stream carries the original samples the transmitter actually consumes. Feed HDMI or a signal analyzer without applying speaker gain or mute to the monitor audio.

| Design choice | Supported configuration |
|---|---|
| Audio | 8, 12, 16, 24, 32, 48 or 96 kHz. Word/slot widths of 16/16, 16/32 or 24/32 bits |
| Data | Three 48-bit AXI4-Stream ports. Left channel in the low 24 bits, right in the high 24 bits |
| Control and telemetry | 32-bit AXI4-Lite, 4 KiB address space, level interrupt, fault counters, FIFO levels and peak snapshots |
| Integration | Vivado 2025.2.1, bare-metal C driver and SSM2603 example. External 12.288 MHz clock or synthesis from 100 MHz |
| Scope | The FPGA supplies serial clocks at one common sample rate. Provide separate solutions for the 44.1 kHz family, asynchronous sample rate conversion, DMA or Linux audio support |

![Playback, capture and pre-gain monitor paths](docs/figures/audio-overview.svg)

Solid arrows carry samples. Dashed arrows show control. [Editable diagram](docs/figures/audio-overview.drawio) · [Held-sample front end](docs/product-guide.md#held-sample-front-end)

## Integrate a release

Download the Vivado IP and matching PS driver from the release above, check `SHA256SUMS` and add the extracted `ip_repo` to Vivado. Alternatively, install the same pair with [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) from the application project root.

```sh
fpga-flow ip add EmbeddedAudioIP@0.3.0
fpga-flow ip validate
fpga-flow ip generate
```

Source `.fpga-flow-ip/integrate.tcl` in an empty block design. Add the drivers listed in `drivers.json` and follow the [integration guide](docs/integration.md) for clocks, resets, AXI, PCM and board pins. **Check CLOCK_SOURCE first.** A fresh catalog installation selects an external clock. For the dual-PLL Zybo Z7-20 example append `--set EmbeddedAudioIP.CLOCK_SOURCE=1` to the install command.

Map `s_axi` to a dedicated range. Follow the [programming guide](docs/programming.md) to read ID `0x45414950` at offset `0x00` and ABI `0x00010000` at `0x04`. In digital loopback, playback and capture counts should advance without new faults. Recreate existing instances and review connections when migrating to `ArthurPanFPGA:audio:embedded_audio_ip:1.0`.

## Verify and deliver from source

Run from the independent IP checkout with FPGAFlow 1.5 and Python 3.15. Review the design contract and acceptance plan before running host checks and building the bilingual PDFs.

```sh
fpga-flow ip review cdc
fpga-flow ip acceptance plan
fpga-flow validate --suite host
fpga-flow build --stage product_guides --with-deps
fpga-flow ip delivery plan
```

Install FPGAFlow with the `docs` extra, Pango, Noto Sans, Noto Sans CJK SC and DejaVu Sans Mono for PDF generation. Full regression and delivery also require Vivado XSim, GCC and Yosys. See the [product guide](docs/product-guide.md). Both PDFs ship separately from the original release archives.

[Validation records](docs/validation.md) identify each tested version. Board tests on 0.1.0 covered digital loopback and codec operation without an analog J5 to J7 cable. Version 0.2.0 added front-end verification. Run `fpga-flow ip acceptance audit` to assess the current checkout.

[Changelog](CHANGELOG.md) · [Hardware license](LICENSES/CERN-OHL-W-2.0.txt) · [Software license](LICENSES/Apache-2.0.txt) · [Documentation license](LICENSES/CC-BY-4.0.txt)
