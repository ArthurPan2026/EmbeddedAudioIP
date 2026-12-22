# EmbeddedAudioIP

**v1.2.0** 新增可选的异步采样率转换和 EVIP 采样参考。详见[接线和限制](docs/asrc.zh-CN.md)。

**实板短测**　Zybo Z7-20 上，44.1 转 48 kHz 的三组频偏测试共播放并采集 72 万帧，未见传输错误。J5 接 J7，麦克风仅测驱动配置。首次通用初始化出现左声道失真，板级双工示例采用静音预偏置。

[English](README.md) · **简体中文**　|　[产品手册](docs/product-guide.zh-CN.md) · [接入指南](docs/integration.zh-CN.md) · [验证记录](docs/validation.zh-CN.md) · [下载 v1.2.0](https://github.com/ArthurPan2026/EmbeddedAudioIP/releases/tag/v1.2.0)

**面向 Zynq-7000 的全双工立体声 I²S 主机。** 在可编程逻辑中连接 AXI4-Stream PCM 与外部音频编解码器。监听端口只输出发送器实际取走的原始样本，便于同步送往 HDMI 或信号分析模块。调整扬声器增益或静音时，监听数据保持原始幅值。

**耳机接入**　使用 `ea_start_managed`、`EA_MINUS_4_DB` 和 32 帧发送队列。保持前导零帧直到 OPEN 应答并完成渐变。短暂静音用 HOLD，换路前用 CLOSE。原有 `ea_start_safe` 可继续用于兼容设计。详见[驱动时序](docs/programming.zh-CN.md)。

三次独立上电预热后共测 3,180 次静音写入，最大相邻跳变为 0.03406% FS。持续音调音的高频残差、串扰和断供边界见[回环实测](docs/validation.zh-CN.md)。板载 ADC 无法覆盖电源开关接通的瞬间。

| 选型项 | 支持范围 |
|---|---|
| 音频格式 | 8、12、16、24、32、48、96 kHz。有效位宽与槽宽支持 16/16、16/32、24/32 |
| 数据接口 | 3 路 48 位 AXI4-Stream。低 24 位为左声道，高 24 位为右声道 |
| 控制与观测 | 32 位 AXI4-Lite、4 KiB 地址空间、电平中断、故障计数、队列水位和峰值快照 |
| 集成环境 | Vivado 2025.2.1、裸机 C 驱动、SSM2603 示例。外部 12.288 MHz 或由 100 MHz 生成音频时钟 |
| 设计边界 | FPGA 提供串行时钟，收发共用采样率。若需 44.1 kHz 时钟族、异步采样率转换、DMA 或 Linux 声卡驱动，需另行设计 |

![播放、采集和增益前监听通路](docs/figures/audio-overview.zh-CN.svg)

实线表示样本传输，虚线表示控制通路。[可编辑图源](docs/figures/audio-overview.zh-CN.drawio) · [保持型音源前端](docs/product-guide.zh-CN.md#保持型音源前端)

## 断供时的实际表现

v1.0.0 历史对照中，Zybo Z7-20 的 J5 输出经线缆回接 J7。48 kHz 下，32 帧播放队列断供 35 帧时，左声道最大相邻采样差从满量程的 29.38% 降至 2.75%。保护会提前降低音量，恢复时可能延长静音。切换音源前请先执行软静音。

![实测断供与恢复波形](docs/measurements/loopback.zh-CN.png)

[七档采样率实测](docs/validation.zh-CN.md) · [原始统计表](docs/measurements/rates.csv)

## 接入现有工程

从本版 Release 获取配套的 Vivado IP 与 PS 驱动，核验 `SHA256SUMS` 后将 `ip_repo` 加入 Vivado。只有在 [FPGAFlow](https://github.com/ArthurPan2026/FPGAFlow) 使用的目录已收录 1.2.0 时才使用下列命令。

```sh
fpga-flow ip add EmbeddedAudioIP@1.2.0
fpga-flow ip validate
fpga-flow ip generate
```

在空白 Block Design 中执行 `.fpga-flow-ip/integrate.tcl`。按 `drivers.json` 引入驱动，并根据[接入指南](docs/integration.zh-CN.md)连接时钟、复位、AXI、PCM 和板级引脚。**先核对 CLOCK_SOURCE**，1.2.0 清单默认使用 100 MHz 输入，Zybo Z7-20 示例使用双 PLL，若要显式指定可追加 `--set EmbeddedAudioIP.CLOCK_SOURCE=1`。

将 `s_axi` 映射到独立地址段。按[寄存器和驱动](docs/programming.zh-CN.md)读取偏移 `0x00` 的标识 `0x45414950` 和偏移 `0x04` 的 ABI `0x00010000`。数字回环中应看到收发计数递增且错误计数保持不变。由旧版本迁移至 `ArthurPanFPGA:audio:embedded_audio_ip:1.0` 时，重新实例化并检查连接。

## 从源码验证与交付

以下命令在独立 IP 仓库根目录执行，需要 FPGAFlow 2.0.0 和 Python 3.15。先检查契约和验收计划，再执行主机检查与双语 PDF 构建。

```sh
fpga-flow ip review cdc
fpga-flow ip acceptance plan
fpga-flow validate --suite host
fpga-flow build --stage product_guides --with-deps
fpga-flow ip delivery plan
```

构建手册需安装 FPGAFlow 的 `docs` 扩展、Pango、Noto Sans、Noto Sans CJK SC 和 DejaVu Sans Mono。完整回归与交付还需 Vivado XSim、GCC 和 Yosys，详见[产品手册](docs/product-guide.zh-CN.md)。双语 PDF 独立交付，历史发布包保持原样。

[验证记录](docs/validation.zh-CN.md)列出复现步骤、测试范围和实测数据。使用 `fpga-flow ip acceptance audit` 检查本地工程。

[版本记录](CHANGELOG.zh-CN.md) · [硬件许可](LICENSES/CERN-OHL-W-2.0.txt) · [软件许可](LICENSES/Apache-2.0.txt) · [文档许可](LICENSES/CC-BY-4.0.txt)
