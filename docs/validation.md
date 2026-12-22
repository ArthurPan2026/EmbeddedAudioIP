# Validation record

**English** · [简体中文](validation.zh-CN.md)

## 1.2.0 · Zybo Z7-20 short loopback

One image switches between direct PCM and conversion. J5 headphone out feeds J7 line in at 48 kHz, 24 bits in 32-bit slots. Nine 0.5 s direct windows and three 5 s conversion windows total 19.5 s excluding prefill, reference checks and initialization. Each conversion window retains its final 0.5 s of PCM.

| Test | Final result |
|---|---|
| Routed fixture | WNS +0.770 ns, WHS +0.224 ns, pulse +3.000 ns, minimum slack for three skew groups +4.085 ns. All 8,642 nets routed |
| Digital loop | 24,000 pseudorandom stereo pairs matched exactly |
| Analog | 1 kHz at −6 dBFS, headphone code 118. Left and right THD+N from 20 Hz to 20 kHz measured −72.27 and −71.27 dB with 0.048 dB gain difference |
| Single-channel drive | At 1 kHz and −12 dBFS, the opposite channel's tone relative to the driven channel measured −108.08 and −106.83 dB. This is a single-bin result |
| Gain and starvation | Gain reached silence and recovered. Deliberate starvation produced 3,736 underrun frames. The next normal window had no errors |
| Reference | 48 pulses per normal 1 ms window. Timeout and early edges revoked validity. Faults persisted across relock and cleared on disable |

**44.1 to 48 kHz** uses a phase accumulator to inject drift. Levels latch at destination ticks. A live read can differ by one frame after an enqueue or retirement. Each case played and captured 240,000 frames with no unexpected underrun, overflow, monitor drop, transport error or clipping.

| Injected ppm | Final correction ppm | FIFO frames | Peak Hz at 2 Hz resolution |
|---:|---:|---:|---:|
| 0 | +0.34 | 128–129 | 1378 |
| +1000 | +999.69 | 128–159 | 1380 |
| −1000 | −999.76 | 97–129 | 1376 |

**Initial anomaly and limits.** The first generic initialization run stopped on distorted left audio with a peak of 8,060,268. Both Zybo pre-bias trials passed. The generic sequence also passed after warm-up. Power history and sequencing effects remain confounded. Use the board pre-bias path. These results do not establish cold-start reliability. Four PS DDR negative-delay warnings came from the board preset. The PS initialization script matched the reference BSP. CDC reported one configuration synchronizer and 163 mailbox warnings. All three bus skew groups passed.

57 XSim cases, driver checks, 35 integer model cases and formal checks for the reference, queues and output controls passed. MIC IN coverage is limited to mock bus configuration and failure handling. J6, independent oscillators, physical headphone loads, the full HDMI chain and long-term thermal drift were not tested.

[UART log](measurements/v120-uart.txt) · [Direct window metrics](measurements/v120-metrics.csv) · [Timing and image digest](measurements/v120-timing.csv). Exclude fault and mute windows from steady-state audio quality metrics.

### Reproduce the short test

Connect only J5 to J7. Remove headphones and speakers. Select JTAG mode. Use a clean build directory with matching source and IP archive, NumPy, SciPy and pyserial. Replace USB_SERIAL with the serial without its channel suffix. These commands reset the board and load a temporary image. Do not wire J5 directly to J6.

```sh
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
unzip EmbeddedAudioIP-1.2.0-vivado-2025.2.1.zip -d build/ea120
vivado -mode batch -source examples/loopback/board.tcl -tclargs 48000 32 short
(cd build/ea120 && python3 ../../examples/loopback/timing.py)
bash examples/loopback/compile.sh short
EA_SHORT=1 python3 examples/loopback/run.py accept 48000_32 USB_SERIAL
python3 examples/loopback/short_verify.py build/ea120/accept
```

## 1.2.0 · Standalone adapters

Vivado 2025.2.1 routed the 192 kHz to 48 kHz adapter with tracking on XC7Z020-1 at 100 MHz with 2 ns I/O delays. Setup slack was +1.294 ns and hold slack +0.199 ns. Usage was 707 LUTs, 411 FFs, 10 BRAM tiles and 4 DSPs. Other input rates were not individually routed.

The integer model ran for five seconds per input rate at −1000, −100, 0, +100 and +1000 ppm across all seven rates. The largest deviation from the target level was 33 frames. Reference pulse properties use a reduced clock ratio and a 96-step bound. See [limits](asrc.md).

## 1.1.0 · Release RTL checks

The release RTL was checked against its predecessor for 80,000 cycles. The largest sum of squares is 1,024 × (−32,768)² = 2⁴⁰. A 40-bit unsigned accumulator would wrap at that exact input.

On XC7Z020-1 the routed standalone design used 1,617 LUTs and 2,829 FFs. Setup and hold slack were +1.217 and +0.225 ns. The Zybo Z7-20 headphone-to-Line In fixture had separate margins of +1.223 and +0.220 ns.

At 48 kHz with 32-bit slots, 70 windows recorded 10,296,000 frames accepted and as many received. No missing frames, jumps, underflows, overflows, drops or transport errors were recorded. Only two mode 96 windows reported digital mismatch counts, both zero. The other 68 windows did not report that field. These measurements do not establish analog fidelity across all configurations.

## 1.0.1 checks on 2026-12-18

56 XSim cases include the previous 52, all 101 × 101 volume pairs checked frame by frame and three managed configurations. C driver tests passed. Temporal induction covered local gain bounds, monotonicity, normal step size, pin permission and fault interlocks. The 12-step FIFO and legacy guard checks do not establish system liveness. The routed standalone 48 kHz 24/32 design at depth 32 used 2,334 LUTs, 4,357 FFs, no BRAM and four DSPs. WNS was +0.675 ns and WHS +0.222 ns.

Disconnect headphones and speakers and connect J5 to J7. Follow the build steps below through board.tcl on this branch, then run the following commands. Wait for readback before each power cycle and give each trial a new directory name.

```sh
bash examples/loopback/compile.sh managed
python3 examples/loopback/run.py Cold101A 48000_32 USB_SERIAL
```

Each independent start used the playback warm-up before enabling the ADC. Each run recorded 18 × 50,638 stereo frames. Window 1 alternated 95% and 100% 14 times during a −10 dBFS 250 Hz tone. The table shows the median absolute peak in the next 500 frames after a bidirectional fourth-order 3 kHz high-pass filter. Windows 6 through 15 issued 1,060 writes at 480-frame intervals with digital silence. The maximum step excludes gaps between windows. Windows 16 and 17 tested HOLD and OPEN. Windows 3 and 4 changed analog gain as a control.

| Start | Left / right median peak (dBFS) | Maximum silent step (% FS) |
| --- | --- | --- |
| 1 | −74.11 / −73.95 | 0.032723 |
| 2 | −74.38 / −74.28 | 0.032151 |
| 3 | −73.83 / −73.88 | 0.034058 |

There were no capture gaps, error flags or near-rail samples. These measurements exclude switch-on, the interval before warm-up and actual headphone loading. The historical 1.0.0 results below use command paths updated for the current branch.

### Paired comparison and failure boundaries

![Silent sweep and in-tone changes](measurements/comparison.png)

On the same 1.0.1 bitstream, run SAFE first three times and managed first three times. Fit a sine and DC over 48,000 frames per steady window. The table averages six results in dB and uses the median peak method above. See [per-run metrics](measurements/quality.csv) and [power cycle and reload data](measurements/results.csv).

| Metric, left / right | SAFE | Managed |
|---|---|---|
| Median high-pass peak during adjustment, dBFS | −69.11 / −69.65 | −74.51 / −74.32 |
| DC-removed silence RMS, dBFS | −86.02 / −85.83 | −86.04 / −85.89 |
| 997 Hz fundamental peak, dBFS | −15.615 / −15.689 | −15.615 / −15.689 |
| Full-band residual / fundamental RMS, dB | −67.36 / −66.99 | −67.33 / −66.95 |
| Left to right / right to left leakage, dBc | −110.52 / −111.10 | −107.73 / −111.27 |

Mean left-to-right leakage increased by about 2.8 dB. Managed runs ranged from −111.34 to −102.82 dBc. Six trials cannot isolate an RTL effect. The 73–74 frame impulse offset includes converters and queuing. Residuals include unweighted noise and distortion.

![Switching waveform and residuals](measurements/waveform.png)

Alternating 0% and 100% every millisecond introduces modulation and produced a high-pass peak of −61.94 dBFS on the tone. Across [280 induced gaps](measurements/edges.csv), pausing supply for 23 RX frames could trigger an early fade with a 2.16% FS left step. Tested gaps of 34 frames and above produced underruns. Refill a 32-frame queue before it reaches the 16-frame watermark. Use a deeper queue or finish CLOSE before a long stall. A zero underrun count alone cannot exclude audible fades.

## 1.0.0 acceptance on 2026-12-18

Run the host and simulation suites with FPGAFlow 1.5. The final fixed-input run passed 52 XSim cases. Raw and protected playback covered all seven rates in 16/16, 16/32 and 24/32 formats. Random queue tests exercised depths 16 through 1024 in powers of two. The other three cases cover AXI4-Lite, the guard and meter, and held PCM. Both C tests passed. Yosys checked the depth-four FIFO model and seven guard configurations for 12 steps. These bounds do not prove indefinite behavior.

On Zybo Z7-20 with SSM2603, connect J5 to J7 only. Disconnect headphones and speakers. The test resets the target over JTAG and includes full-scale signals. Use a clean build directory, the tool versions below, NumPy, SciPy and pyserial. Replace USB_SERIAL with the adapter serial without its channel suffix. Use Python with assertions enabled. The loopback image uses the reference PS configuration and BSP, plus two test GPIOs accessed by address.

```sh
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
mkdir -p build/ea101/final
vivado -mode batch -source tools/package.tcl -tclargs build/ea101/final/ip_repo/ArthurPanFPGA/embedded_audio_ip
vivado -mode batch -source examples/loopback/board.tcl -tclargs 48000 32
bash examples/loopback/compile.sh -DFULL -DSOAK=180
python3 examples/loopback/run.py Line48 48000_32 USB_SERIAL
python3 examples/loopback/verify.py build/ea101/final/Line48
(cd build/ea101/final && python3 ../../../examples/loopback/timing.py)
```

For other rates change both the board arguments and the run profile. Use a fresh directory name per run. At 48 kHz substitute -DEDGE, -DSWITCH or -DGUARD for the FULL and SOAK options. Repeat GUARD with TX depth 1024. Each trial stores 0.5 s of stereo signed 24-bit samples in little-endian 32-bit words per window after 0.2 s warm-up. The long test checks the entire interval on the PS against the previous millisecond of the periodic signal with a 1% full-scale threshold. The short recording cannot capture power-on transients.

| 48 kHz measurement | Result |
|---|---|
| 1 kHz at −6 dBFS, headphone code 118, unity | THD+N −72.44 / −72.21 dB over 20 Hz to 20 kHz. Channel difference 0.049 dB |
| Left channel, 250 Hz at −6 dBFS | Largest adjacent step as a fraction of full scale was 0.98% steady, 0.98% for gain changes and 0.98% for mute |
| Gaps of 35 and 1027 frames, eight repetitions each | Left step fell from 29.38% to 2.75% at depth 32 and from 29.16% to 0.98% at depth 1024. Refill increased silent slots from 8 to 16 and from 8 to 296 |
| Invert a live sine wave | 54.18% left step without a transition. All 128 driver-mediated switches passed the 2% step, silence and recovery checks |
| 12 kHz repeating positive-positive-negative-negative waveform | With a −4 dB cap, effective gain changed by 0.0024 dB between −12 and 0 dBFS. This is a static ceiling, not a true-peak detector |

The loop includes the DAC, cable and ADC. These measurements do not characterize a headphone load, microphone input, external clock loss, independent jitter or thermal drift. A low watermark can attenuate audio before the FIFO empties. Continue feeding zeros through transitions. See PCM-001 for digital alignment checks. The watermarks and recovery results depend on this FIFO and serializer.

### Seven-rate board loopback

Dual PLLs, 24-bit samples and 32-bit slots. The 11 runs cover 446 windows and 26036000 frames including injected gaps and digital controls. All 11000 protected starts avoided unexpected underruns. Each of 132 fault injections triggered TX underrun, RX overflow and monitor drop. The seven normal runs covered 23588000 frames without unexpected underruns, overflows, monitor drops or capture sequence gaps. Dual-tone endurance tests totaled 390 seconds. The 16-bit formats were simulated only.

| Rate (kHz) | Soak (s) | Left THD+N (dB) | Right THD+N (dB) | Loop delay (frames) |
|---|---|---|---|---|
| 8 | 30 | −68.19 | −68.49 | 38 |
| 12 | 30 | −67.72 | −68.17 | 39 |
| 16 | 30 | −74.33 | −74.65 | 39 |
| 24 | 30 | −71.96 | −71.67 | 38 |
| 32 | 30 | −72.06 | −71.54 | 40 |
| 48 | 180 | −72.44 | −72.21 | 38 |
| 96 | 60 | −72.75 | −72.52 | 17 |

1 kHz at −6 dBFS, headphone code 118 and unity gain. The band starts at 20 Hz and ends at 20 kHz or one bin below Nyquist, whichever is lower. Both channels correlated negatively with the digital pseudorandom reference at every rate and had matching delays. Check polarity and delay before mixing with dry audio. [Rates, gains and single-tone crosstalk](measurements/rates.csv) · [Timing margins and image digests for eight builds](measurements/timing.csv)

![Stalls and recovery for both queue depths](measurements/loopback.png)

Each depth covered 14 gap lengths and eight repeats per mode. The labels show maximum adjacent steps, which alone cannot predict audibility. For a 30-frame gap at depth 32, neither mode underruns and early attenuation increases the step from about 0.98% to 2.78%. [32-frame data](measurements/guard-32.csv) · [1024-frame data](measurements/guard-1024.csv)

## Historical 0.3.0 acceptance and reproduction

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

## Historical 0.1.0 analog test plan

Connect J5 to J7 with a stereo cable, disable bypass, select line input and lower headphone gain. Capture PCM for single-channel, two-tone, silence and sweep tests. Check order, clipping, frequency, gain imbalance, crosstalk and correlation delay. Test J6 separately. Long runs must cover error deltas, resets, temperature drift and route changes.
