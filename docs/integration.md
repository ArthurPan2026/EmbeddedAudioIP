# Integration and timing constraints

**English** · [简体中文](integration.zh-CN.md)

Use `ssm_zybo_PrepareLine` for 48 kHz, 24-bit Zybo Z7 line loopback. Hold external mute through headphone pre-bias and ADC activation. Unmute after prefill. J6 microphone coverage is driver-only. Do not connect J5 directly to J6.

## Migrating an existing design

Regenerate the instance with coreRevision 5 and check BUILD for 0x00010001. CLOCK_SOURCE=1 defaults to two PLLs with a 100 MHz reference. Select 0 explicitly for external 12.288 MHz. Use 32 TX frames for low latency or 1024 for millisecond stalls, with RX_DEPTH and MON_DEPTH set to 32. The respective prefill thresholds are 24 and 768 frames. Follow the [playback sequence](programming.md) to select managed headphone output or legacy EA_SAFE.

Add `ip_repo` to the Vivado IP catalog and instantiate `ArthurPanFPGA:audio:embedded_audio_ip:1.0`. Connect `aclk` (100 MHz in the example), active-low `aresetn` and `audio_ref_clk`. Hold reset until the reference is stable. Map `s_axi` to a free 4 KiB region. AXI and all streams share aclk.

![I²S and PCM paths](figures/audio-overview.svg)

*Fig. 1. Playback, monitor, capture and control paths, from top to bottom.* [Draw.io source](figures/audio-overview.drawio)

## Stream contract

| Port | Behavior |
|---|---|
| s_axis_pcm_tx | Transfer one stereo frame on TVALID and TREADY. TX disabled drives TREADY low. Hold data and valid until accepted |
| m_axis_pcm_rx | Hold the oldest frame during stalls. Slow consumers can lose new frames |
| m_axis_pcm_monitor | Return only consumed samples before DAC gain and mute. Underflow silence generates no sample |
| sample_ce | One aclk pulse per serial frame boundary. Preload the first sample before the first pulse |
| errors / irq | Four sticky faults and a masked level interrupt. Disable unused streams or tie TREADY high |

The [PCM contract](../contracts/pcm-contract.json) packs left into the low 24 bits and right into the high 24. Left-align 16-bit sources within each channel. There is no TLAST, TKEEP or TSTRB. BITS=16 truncates only at I²S output. Monitoring retains full precision. FIFOs absorb temporary rate differences on a common sample timebase.

## Clocks and pins

| CLOCK_SOURCE | Reference | Derivation |
|---|---|---|
| 0 | 12.288 MHz | Direct. Reset the system on clock loss |
| 1 | 100 MHz | PLL1 ×12 ÷25 to 48 MHz, PLL2 ×32 ÷125 to 12.288 MHz |
| 2 | 100 MHz | MMCM ×48 ÷5 ÷78.125 to 12.288 MHz |

The master drives MCLK and BCLK through ODDR, plus tx_lrclk and rx_lrclk. Default BCLK = 48000 × 2 × 32 = 3.072 MHz. Change data on falling edges and sample on rising edges. LRCLK low selects left. Each transition precedes the next MSB by one clock.

| Zybo Z7-20 pins | Signals in order |
|---|---|
| R17, R19 | mclk_out, bclk |
| T19, Y18 | tx_lrclk, rx_lrclk |
| R18, R16 | tx_sdata, rx_sdata |
| P18 | codec_muten, active low |
| N18, N17 | PS I²C0 EMIO SCL, SDA |

See [board.xdc](../examples/zybo/board.xdc) and the SSM2603 schematic. Use J5 for headphones, J7 for line input and J6 for microphone. The seven-bit codec address is 0x1A.

## Integration checklist

1. Load [ea_cdc.xdc](../ip/constraints/ea_cdc.xdc) at top level with the actual ports and hierarchy. The template assumes one instance at 48 kHz with 32-bit slots. Recalculate the first generated clock divider as `12288000 / (2 × RATE × SLOT)` after a change. Give each instance unique clock names.
2. XGUI lists individual choices. A 24-bit word requires a 32-bit slot. `ea_engine` also checks combinations. Recheck I/O timing and resources on other boards. The SSM2603 example uses ±12 ns output and −2 to +32 ns input relative to falling BCLK. Exceptions cover static mute and designated synchronizer inputs.
3. Requests and acknowledgments cross two stages. Hold each word until consumed. Check forward, feedback and capture in `report_bus_skew` with 8 ns max delay and 5.5 ns skew. Avoid blanket false paths.
4. Mute and stop before changing independently synchronized controls such as loopback. Wait for settling before restarting. Reset discards in-flight data. Stop the source and drain queues first for lossless transitions.
5. Check synthesis, then routed setup, hold, pulse width, CDC, bus skew and DRC. See [board.tcl](../tools/board.tcl). Archive `build/vitis-final` before rebuilding the Vitis platform and application in a fresh workspace.
