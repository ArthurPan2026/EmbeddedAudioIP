# EmbeddedAudioIP

[English](README.md) · **简体中文**

面向 Zynq-7000 的双声道 I²S 主机。把 AXI4-Stream PCM 接到外部音频 Codec，支持同时播放、采集，并将实际取走的原始播放样本单独送给 HDMI 等消费者。PS 通过 AXI4-Lite 查看时钟域状态、队列水位、丢样和峰值。**0.2.0 增加可选的[保持型音源输入前端](#保持型音源的可选输入前端)。** 0.1.0 独立 IP 实板基线为 Zybo Z7-20、SSM2603、48 kHz、24 位、32 位槽。

![播放、监听与采集通路](docs/figures/audio-overview.zh-CN.svg)

*图 1. 实线表示样本，虚线表示控制。监听端回传实际消费的原始样本，取样点位于 DAC 增益与静音之前。* [Draw.io 图源](docs/figures/audio-overview.zh-CN.drawio)

**源码与正式包**　[v0.3.0](https://github.com/ArthurPan2026/EmbeddedAudioIP/releases/tag/v0.3.0) 使用 `ArthurPanFPGA:audio:embedded_audio_ip:1.0`。v0.2.0 及更早版本使用旧厂商标识，迁移时请重新实例化并检查连线。可直接使用 Vivado，也可选用 [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) 的官方目录。

```sh
fpga-flow ip add EmbeddedAudioIP@0.3.0
fpga-flow ip validate
fpga-flow ip generate
```

## 选型数据

| 项目 | 已实现范围 |
|---|---|
| IP 标识 | `ArthurPanFPGA:audio:embedded_audio_ip:1.0`，coreRevision 1，寄存器 ABI 0x00010000 |
| 接口 | 3 路 48 位 AXI4-Stream，32 位 AXI4-Lite，4 KiB 地址空间，电平 IRQ，独立 TX/RX LRCLK，共用 BCLK |
| 音频 | 双声道二补码，左低右高。I²S 延迟一位，下降沿发送、上升沿接收。支持 16/16、16/32、24/32 位有效字长与槽宽组合 |
| 采样率 | 综合时选择 8、12、16、24、32、48、96 kHz，21 种组合已经 RTL 仿真。随附板级 XDC 针对 48 kHz、32 位槽 |
| 时钟 | 外部 12.288 MHz、100 MHz 输入的双 PLL 或单 MMCM。双 PLL 为 Zybo 示例默认值 |
| 缓冲与故障 | 每队列 16 至 1024 个立体声帧，深度取 2 的幂。TX 空时补零，RX 或监听队列满时丢弃新样本并记账 |
| 控制 | 硬件静音、独立 DAC 增益和渐变、串行数字回环、64 位累计量、快照、IRQ 屏蔽与写 1 清除 |
| PS 支持 | C 驱动，Zynq XIicPs 适配器，SSM2603 播放、线路输入、麦克风选择、音量和静音 |
| 设计范围 | 单个同步采样率，FPGA 提供串行时钟。未包含异步采样率转换、DMA、44.1 kHz 时钟族或 Linux 声卡驱动 |

## 保持型音源的可选输入前端

`ip/adapters/ea_held_pcm.sv` 用于模拟器等持续输出有符号 16 位样本的音源。使用前端时，100 MHz 输入时钟与 48 kHz 的 `frame_ce` 必须同源。在每个 `frame_ce` 采集 `pcm`，通过外部 FIFO 处理 AXI 背压。已有标准 PCM 流的设计可直接接入 TX。

- 按时间加权积分到 192 kHz，经 191 抽头线性相位 FIR 降至 48 kHz。输出为 24 位双声道，左声道在低位。固定增益为 3125/4096，预留约 2.35 dB，另有约 3.73 Hz 的直流阻断和输出饱和保护。
- FIR 系数由 SciPy `firwin(191, 23000, fs=192000, window=('kaiser', 8))` 生成，按 2¹⁸ 量化并校准中心抽头。131072 点频响计算中，单独 FIR 在 0～20 kHz 的偏差小于 0.001 dB，26～96 kHz 阻带峰值低于 −80 dB。积分窗、高通、模拟电路和原始音源的影响另计。
- `START_GUARD` 默认关闭。设为 1 时，额外缓存 128 帧（2.67 ms），启动或连续 256 帧全零后等待 100 帧非零输入，连续 8 帧全零重置资格计数。两声道一起开启。它可能滤掉静音之后独立的极短音效。
- `python3 tools/check.py` 会运行 `tb_held`，检查单侧短脉冲、左右隔离、1 kHz 通带、30 kHz 阻带和复位。

## 验证结果

Vivado 2025.2.1，xc7z020clg400-1，完整参考设计，包括 PS 接口、AXI 互连和双音源。下表不能直接当作裸 IP 的面积或整机的时序。

| 检查 | 结果 |
|---|---|
| 布线后时序 | WNS +1.313 ns，WHS +0.224 ns，TNS、THS 均为 0，最小总线偏斜裕量 +4.178 ns |
| 资源 | 1241 LUT、2443 寄存器、0 BRAM、2 DSP、2 PLL、4 BUFG |
| CDC 与 DRC | CDC Critical 0，CDC-6 1 项、CDC-15 114 项。DRC Error 0，DSP 流水线建议 8 项 |
| 主机与仿真 | 21 种串行配置、AXI4-Lite、Codec C 测试、FIFO 有界检查、Codec CBMC 通过 |
| JTAG 数字回环 | 2 秒 96001 帧，左、右峰值 524288、262144，错误 0 |
| JTAG Codec 模式 | SSM2603 初始化成功，10 秒 480000 帧，TX、RX 均为 480000，错误 0，结束后硬件静音 |
| 验证边界 | 未接 J5→J7 回环线。尚未测量模拟信噪比、失真、串扰、端到端延迟、引脚抖动和长时间漂移 |

## 快速开始

在仓库根目录运行。主机回归依赖 Python 3、Vivado XSim、GCC 和 Yosys。硬件构建需要 Vivado 2025.2.1 和 Digilent Zybo Z7-20 1.2 板卡文件。

```sh
python3 tools/check.py
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
python3 tools/board.py <usb-serial>
```

将最后一行的占位符替换为 USB 设备序列号，省略 JTAG 通道后缀。脚本通过 JTAG 重置整板，测试期间 J5 短时输出双音。请先降低外接设备音量。成功后打印 `EA_JTAG_PASS`。仅需可复用 IP 时可直接运行 `fpga-flow --project fpga-project.toml build --stage release --with-deps`，在本地生成两份 ZIP 和 SHA256SUMS。

## 文档导航

- [接入和时钟约束](docs/integration.zh-CN.md)说明流接口、时序、CDC、板卡连接和构建。
- [寄存器和驱动](docs/programming.zh-CN.md)说明初始化顺序、快照与错误处理。
- [测试及证据](docs/validation.zh-CN.md)列出测试条件、实测值和未覆盖项目。
- [版本记录](CHANGELOG.zh-CN.md)记录工程状态。硬件和软件许可文本见 [LICENSES](LICENSES/)。
