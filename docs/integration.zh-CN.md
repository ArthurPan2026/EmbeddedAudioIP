# 接入和时钟约束

[English](integration.md) · **简体中文**

Zybo Z7 的 48 kHz、24 位线路回录使用 `ssm_zybo_PrepareLine`。保持外部静音，先建立耳机偏置，再开启线路 ADC，预填后解除静音。J6 麦克风仅验证了驱动配置，禁止将 J5 直接接 J6。

## 从旧版迁移

选择 coreRevision 5，重新生成实例并检查 BUILD 为 0x00010001。默认 CLOCK_SOURCE=1 使用 100 MHz 双 PLL。外部 12.288 MHz 设计须显式选择 0。低延迟可用 32 帧 TX，供数可能中断数毫秒时可用 1024 帧 TX，并将 RX_DEPTH、MON_DEPTH 设为 32。预填水位分别为 24 和 768 帧。按[播放顺序](programming.zh-CN.md)选择受控耳机输出或原有 EA_SAFE 模式。

![音频数据通路](figures/audio-overview.zh-CN.svg)

*图 1. 自上而下依次为播放、监听、采集和控制通路。* [Draw.io 图源](figures/audio-overview.zh-CN.drawio)

## 数据通路

在 Vivado 里把 `ip_repo` 目录加入 IP Catalog，实例化 `ArthurPanFPGA:audio:embedded_audio_ip:1.0`。接入 `aclk`、低有效 `aresetn`、`audio_ref_clk`。AXI 和三个 PCM 接口共享 aclk。板级示例用 100 MHz aclk。外部复位应覆盖参考时钟不稳定期。将 s_axi 映射到不重叠的 4 KiB 地址区。

| 接口 | 时序与语义 |
|---|---|
| s_axis_pcm_tx | 每次 TVALID 且 TREADY 收下一个立体声帧。TX 关闭时 TREADY 为 0。上游等待期间维持数据与有效位 |
| m_axis_pcm_rx | 采集到的帧，背压时保持队首。消费速率过低时新增帧可能丢失 |
| m_axis_pcm_monitor | 仅在播放侧取走样本后写入，内容为独立增益与静音之前的 PCM。欠流补零不生成监听样本 |
| sample_ce | 每个串行帧边界反馈一个 aclk 周期的脉冲。需要预送首个样本，不能以本脉冲作为第一帧供数的前提 |
| errors / irq | 四种粘滞故障和屏蔽后的电平中断。未用的输出流应关闭对应功能，或驱动 TREADY 为 1 |

PCM 格式见 [pcm-contract.json](../contracts/pcm-contract.json)。一个 48 位传输中左侧为低 24 位，右侧为高 24 位。16 位音源放在每个声道的高 16 位。无 TLAST、TKEEP 和 TSTRB。配置 BITS=16 只对 I²S 取高位，监听端保留原始精度。两路共用样本时基，队列只能吸收暂时的速率差异。

## 时钟和管脚

| CLOCK_SOURCE | 输入 | 计算方式 |
|---|---|---|
| 0 | 外部 12.288 MHz | 直通。外部系统必须保证源稳定，并在失钟时复位 |
| 1 | 100 MHz | PLL1 ×12 ÷25 得到 48 MHz，PLL2 ×32 ÷125 得到 12.288 MHz |
| 2 | 100 MHz | MMCM ×48 ÷5 ÷78.125 得到 12.288 MHz |

I²S 主机产生 MCLK、BCLK、tx_lrclk 和 rx_lrclk。默认 BCLK = 48000 × 2 × 32 = 3.072 MHz。数据在下降沿更新，接收端在上升沿采样。LRCLK 为低对应左声道，转换比下一字的最高位提前一拍。转发 MCLK、BCLK 使用 ODDR。

| Zybo Z7-20 | 信号 |
|---|---|
| R17、R19 | mclk_out、bclk |
| T19、Y18 | tx_lrclk、rx_lrclk |
| R18、R16 | tx_sdata、rx_sdata |
| P18 | codec_muten，低电平静音 |
| N18、N17 | PS I²C0 EMIO 的 SCL、SDA |

管脚见 [board.xdc](../examples/zybo/board.xdc)。Zybo 板级配置参照原理图的 SSM2603 页面。使用 J5 耳机输出、J7 线路输入、J6 麦克风输入。PS 通过 7 位地址 0x1A 访问 Codec。

## 集成检查

1. 在顶层显式加载 [ea_cdc.xdc](../ip/constraints/ea_cdc.xdc)，绑定实际端口名与实例层次。默认模板假设单实例、48 kHz、32 位槽。改变 RATE 或 SLOT 后，按 `12288000 / (2 × RATE × SLOT)` 重算第一个 generated clock 的整数分频比。在每个实例上使用唯一的时钟名。
2. XGUI 列出单参数候选。选择 24 位数据时必须配 32 位槽。组合检查还在 ea_engine 中执行。换板需复核 I/O 时序和时钟资源。参考工程给 SSM2603 输出路径设置 ±12 ns，输入相对 BCLK 下降沿给出 −2 至 +32 ns。这里只对静态硬件静音和指定同步器入口使用例外。
3. 请求、应答各经两级同步。发端把完整字保持到接收端消费。forward、feedback、capture 三个邮箱分别限制数据路径 8 ns、总线偏斜 5.5 ns。不要用覆盖这些约束的整域 false path。检查 report_bus_skew 中三组路径都存在。
4. 控制位分开同步。切换数字回环等组合选项前先静音、停流，等控制稳定后再使能。软件重置会丢弃在途数据。若消费者要求无损切换，应先停源、排空队列，再由软件协调复位和重启。
5. Vivado 先检查 synth，再检查 route 的 setup、hold、脉宽、CDC、bus skew 和 DRC。参考设计见 [board.tcl](../tools/board.tcl)。Vitis 创建平台和应用使用新工作目录，重复构建前请先归档既有 build/vitis-final。
