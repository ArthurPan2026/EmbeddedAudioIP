# EmbeddedAudioIP

**v1.2.0** adds optional asynchronous rate conversion and EVIP sample timing. See [wiring and limits](docs/asrc.md).

**Board check** · On Zybo Z7-20, three drift cases at 44.1 to 48 kHz played and captured 720,000 frames without transport errors. J5 fed J7. Microphone coverage is driver-only. An initial generic startup distorted the left channel. The duplex example uses muted pre-bias.

**English** · [简体中文](README.zh-CN.md)　|　[Product guide](docs/product-guide.md) · [Integration](docs/integration.md) · [Validation](docs/validation.md) · [Download v1.2.0](https://github.com/ArthurPan2026/EmbeddedAudioIP/releases/tag/v1.2.0)

**Full-duplex stereo I²S master for Zynq-7000.** Connect AXI4-Stream PCM to an external audio codec in programmable logic. A dedicated monitor stream carries the original samples the transmitter actually consumes. Feed HDMI or a signal analyzer without applying speaker gain or mute to the monitor audio.

**Headphone integration**　Use `ea_start_managed`, `EA_MINUS_4_DB` and a 32-frame TX queue. Supply zeros through OPEN acknowledgement and ramp completion. Use HOLD for temporary silence and CLOSE before rerouting. `ea_start_safe` remains available for legacy designs. See [driver sequencing](docs/programming.md).

Across three independent power cycles after warm-up, the largest adjacent step over 3,180 silent writes was 0.03406% FS. See [loopback results](docs/validation.md) for in-tone transitions, crosstalk and stalls. The ADC cannot observe the power-switch instant.

| Design choice | Supported configuration |
|---|---|
| Audio | 8, 12, 16, 24, 32, 48 or 96 kHz. Word/slot widths of 16/16, 16/32 or 24/32 bits |
| Data | Three 48-bit AXI4-Stream ports. Left channel in the low 24 bits, right in the high 24 bits |
| Control and telemetry | 32-bit AXI4-Lite, 4 KiB address space, level interrupt, fault counters, FIFO levels and peak snapshots |
| Integration | Vivado 2025.2.1, bare-metal C driver and SSM2603 example. External 12.288 MHz clock or synthesis from 100 MHz |
| Scope | The FPGA supplies serial clocks at one common sample rate. Provide separate solutions for the 44.1 kHz family, asynchronous sample rate conversion, DMA or Linux audio support |

![Playback, capture and pre-gain monitor paths](docs/figures/audio-overview.svg)

Solid arrows carry samples. Dashed arrows show control. [Editable diagram](docs/figures/audio-overview.drawio) · [Held-sample front end](docs/product-guide.md#held-sample-front-end)

## Playback during a stall

In the v1.0.0 baseline, a stereo cable connected J5 to J7 on a Zybo Z7-20. At 48 kHz with a 32-frame TX queue, a 35-frame stall produced a maximum left-channel step of 29.38% of full scale in raw mode and 2.75% with protection. The guard can attenuate early and extend silence during refill. Soft-mute before changing sources.

![Measured playback during two supply interruptions](docs/measurements/loopback.png)

[Seven-rate validation](docs/validation.md) · [Measurement table](docs/measurements/rates.csv)

## Integrate a release

Verify the release hardware and PS archives against `SHA256SUMS`, then add the extracted `ip_repo` to Vivado. Use these commands only if your [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) catalog contains 1.2.0.

```sh
fpga-flow ip add EmbeddedAudioIP@1.2.0
fpga-flow ip validate
fpga-flow ip generate
```

Source `.fpga-flow-ip/integrate.tcl` in an empty block design. Add the drivers listed in `drivers.json` and follow the [integration guide](docs/integration.md) for clocks, resets, AXI, PCM and board pins. **Check CLOCK_SOURCE first.** The v1 manifest defaults to the 100 MHz dual PLL configuration. To pin that choice explicitly, append `--set EmbeddedAudioIP.CLOCK_SOURCE=1` to the install command.

Map `s_axi` to a dedicated range. Follow the [programming guide](docs/programming.md) to read ID `0x45414950` at offset `0x00` and ABI `0x00010000` at `0x04`. In digital loopback, playback and capture counts should advance without new faults. Recreate existing instances and review connections when migrating to `ArthurPanFPGA:audio:embedded_audio_ip:1.0`.

## Verify and deliver from source

Run from the independent IP checkout with FPGAFlow 2.0.0 and Python 3.15. Review the design contract and acceptance plan before running host checks and building the bilingual PDFs.

```sh
fpga-flow ip review cdc
fpga-flow ip acceptance plan
fpga-flow validate --suite host
fpga-flow build --stage product_guides --with-deps
fpga-flow ip delivery plan
```

Install FPGAFlow with the `docs` extra, Pango, Noto Sans, Noto Sans CJK SC and DejaVu Sans Mono for PDF generation. Full regression and delivery also require Vivado XSim, GCC and Yosys. See the [product guide](docs/product-guide.md). Both PDFs ship separately from the original release archives.

See [validation records](docs/validation.md) for reproduction steps and measured results. Run `fpga-flow ip acceptance audit` to check the local project.

[Changelog](CHANGELOG.md) · [Hardware license](LICENSES/CERN-OHL-W-2.0.txt) · [Software license](LICENSES/Apache-2.0.txt) · [Documentation license](LICENSES/CC-BY-4.0.txt)
