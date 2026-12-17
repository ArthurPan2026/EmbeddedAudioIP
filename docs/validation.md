# Validation and evidence

**English** · [简体中文](validation.zh-CN.md)

## 0.3.0 acceptance and reproduction

With FPGAFlow 1.5, review the acceptance scope in the [product guide](product-guide.md). The table lists checks for this version. Consult the run records of the current checkout for actual results.

| Stage | Checks | Outside scope |
|---|---|---|
| host | Core identity, register offsets, rates, reference divider and bilingual guides | RTL behavior and physical implementation |
| sim | XSim for 21 serial profiles, AXI4-Lite and held PCM, GCC driver tests and bounded Yosys queue checks | Board timing, analog performance and unbounded proofs |
| product_guides | Standalone English and Simplified Chinese PDFs | Final engineering review |
| release | Vivado identity, source consistency and paired hardware and software packages | Board and system acceptance |

### Reproduce the board test separately

Use Vivado and Vitis 2025.2.1 with Digilent Zybo Z7-20 board files 1.2. Archive existing builds before running from the repository root. The last command resets the board over JTAG and plays two tones briefly on J5. Lower external volume first. Replace USB_SERIAL with the device serial number without the JTAG channel suffix.

```sh
python3 tools/check.py
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
python3 tools/board.py USB_SERIAL
```

Check for successful exit and `EA_JTAG_PASS`. Archive the new image, hardware export, application digests and board log separately from the historical measurements below.

## 0.2.0 held PCM

On 2026-12-14, the test system integrated the 100 MHz source at 192 kHz and decimated to 48 kHz stereo with 24-bit words in 32-bit I²S slots.

| Check | Result |
|---|---|
| Regression | 21 formats, AXI4-Lite, codec host tests, bounded FIFO proof and front-end simulation passed |
| Integer model | Both channels bit exact over 6.25 million input clocks and 3000 frames, including full-scale reversals |
| Pin-level simulation | 24000 frames each at 16 and 24 bits matched monitor data at the corresponding precision |

Analog loopback, THD+N and dynamic range remain unmeasured.

## 0.1.0 stand-alone reference

2026-12-13, Vivado and Vitis 2025.2.1, Zybo Z7-20, `ea_system_wrapper`. The bitstream, BSP and application share the same hardware export.

Run `python3 tools/check.py` and require success with EA_CHECK_OK. A 12.288 MHz reference drives seven rates and three word/slot formats. Pin reconstruction on rising edges checks delay, order, slot width, padding, mute and loopback. Other checks cover monitor stalls, overflow, starvation and a separate AXI4-Lite bench.

```sh
cbmc software/ssm2603.c tests/codec.c -Isoftware --unwind 12 --unwinding-assertions
vivado -mode batch -source tools/clocks.tcl
```

Codec tests cover rates, inputs, sequencing, invalid settings and injected I²C failure. CBMC 6.11.0 passed at the indicated bound. Yosys SAT checked reset, occupancy and stalls on a depth-4 FIFO for 12 steps. Both generated-clock designs completed synthesis and routing. These checks leave asynchronous phases and unbounded state spaces open.

## Routed reference

| Metric | Result |
|---|---:|
| Setup WNS / TNS | +1.313 / 0 ns |
| Hold WHS / THS | +0.224 / 0 ns |
| Minimum pulse width slack | +3.000 ns |
| TX minimum setup / hold | +145.873 / +151.300 ns |
| RX minimum setup / hold | +120.536 / +163.988 ns |
| Bus skew slack | +4.277, +4.765, +4.178 ns |
| Unclocked / internally unconstrained endpoints | 0 / 0 |
| CDC-3 / CDC-9 | 8 / 2, Info |
| CDC-6 / CDC-15 | 1 / 114, Warning |
| CDC Critical / DRC Error | 0 / 0 |
| DPIP-1 / DPOP-1 / DPOP-2 | 4 / 2 / 2, Warning |
| LUT / FF / BRAM / DSP | 1241 / 2443 / 0 / 2 |
| BUFG / PLL | 4 / 2 |

CDC-6 covers independently synchronized enables and modes. Account for transients. Review CDC-15 mailbox paths against request/acknowledge, data hold, max_delay and bus_skew. DSP warnings concern multiplier pipelines. check_timing flags two forwarded clocks and static mute. TX/RX values come from timing constraints and await oscilloscope checks.

## JTAG

| Mode | Window | Frames / TX / RX | Startup / window errors |
|---|---:|---:|---:|
| PL serial loopback | 2 s | 96001 / 96001 / 96001 | 0 / 0 |
| SSM2603 line input and tones | 10 s | 480000 / 480000 / 480000 | 0 / 0 |

Left 1 kHz and right 2 kHz peaked at 524288 and 262144 in digital loopback. Codec initialization and final mute succeeded. With no line cable, RX count confirms capture timing only. Cumulative peaks cannot establish analog correctness.

BSP usleep initially gave 479520 frames because rounding to 333 counts per microsecond before multiplication shortened the window by about 10 ms. The Cortex-A9 global timer at CPU 666666687 Hz and prescaler factor 1 targeted 3333333435 ticks in 10 s and overshot by 13 ticks. The limit was ±2 frames. Absolute frequency requires an external instrument.

| Artifact | SHA-256 |
|---|---|
| ea_system_wrapper.bit | `b2d0ea128e6e4bc45a191f6274fd5744088d0fd8c96b7e547607d456ba70425f` |
| audio.xsa | `1ccfa22c5fb3626966ce945b4186a81e9e996e39f5ac60a311519e5fb2a1b1c8` |
| audio_demo.elf | `2736d8f53b4c0468ce588bd422f2edb326fff3ef806524a33e3690664188468e` |

## Open analog tests

Connect J5 to J7 with a stereo cable, disable bypass, select line input and lower headphone gain. Capture PCM for single-channel, two-tone, silence and sweep tests. Check order, clipping, frequency, gain imbalance, crosstalk and correlation delay. Test J6 separately. Long runs must cover error deltas, resets, temperature drift and route changes.
