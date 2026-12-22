# 版本记录

[English](CHANGELOG.md) · **简体中文**

## 1.2.0

新增 Zybo 双工初始化 `ssm_zybo_PrepareLine`、短回环夹具和麦克风路由及故障注入测试。实板结果和首次失真限制见[验证记录](docs/validation.zh-CN.md)。

增加独立的七档输入转 48 kHz 采样率转换器和 EVIP 参考脉冲监视器。I²S 主机的端口、寄存器和采样率保持不变。

## 1.1.0

看门狗提前计算并寄存超时条件，超时生效周期保持不变。电平计用 41 位累加器处理 1,024 个有符号 16 位样本。逐帧增益、静音顺序、队列深度和增益前监听语义均保持不变。

请使用同版驱动并以 coreRevision 4 重新生成实例。Vivado VLNV 保持为 `ArthurPanFPGA:audio:embedded_audio_ip:1.0`，BUILD 仍为 `0x00010001`。

[验证记录](docs/validation.zh-CN.md)

## 1.0.1

**v1.0.1** 在硬件中逐帧调节增益。关闭耳机前，控制器会确认两个完整的零增益帧已经送出。配套使用 coreRevision 3 和同版驱动。

- 增加 OPEN、HOLD、CLOSE，按命令序号和 EPOCH 检查完成。控制器处理静音等待与故障闭锁，保留原有寄存器和增益前监听。
- 增加 Zybo SSM2603 静音预热配置、逐帧增益测试、断供和实板调音记录。参阅[验证记录](docs/validation.zh-CN.md)。

## 1.0.0

- 增加可选的预填充、软静音、水位保护和恢复。CONTROL 位 6 为零时保留直通控制，改变模式前复位音频流。
- 增加增益上限、最接近偶数舍入和实际消费帧计量。非单位增益结果与旧版截断相比可能相差一个 24 位最低有效位。
- 采集与监听深度独立可选，大队列推断块 RAM。增加 Zybo 模拟测试。清单默认时钟改为 RTL 同款双 PLL，迁移时显式指定 CLOCK_SOURCE。
- 保留 ABI 和 VLNV，重新生成 core revision 2 并使用配套驱动。

## 0.3.0

Vivado 标识改为 `ArthurPanFPGA:audio:embedded_audio_ip:1.0`。旧工程请重新实例化并检查时钟、复位、AXI 与 I²S 接线。寄存器 ABI 保持 `0x00010000`。新增机器可读的集成清单，使用 Vivado XSim 独立模式验证 21 种串行配置、AXI4-Lite 和保持型 PCM。

## 0.2.0（2026-12-14）

- 新增 `ea_held_pcm` 输入前端，支持加权积分、191 抽头 FIR 降采样、直流阻断、饱和保护和可选的立体声起音缓冲。
- Vivado 压缩包包含 `ip/adapters/ea_held_pcm.sv`。需要时单独加入设计，原有 IP 的 VLNV、coreRevision 和寄存器保持不变。
- 新增前端仿真和验证记录，详见[测试及证据](docs/validation.zh-CN.md)。

## 0.1.0

- 实现 Verilog 和 SystemVerilog 音频数据通路、I²S 全双工接口、独立 PCM 监听队列和 AXI4-Lite 统计。
- 增加 Vivado IP 封装、Zybo Z7-20 参考工程、SSM2603 驱动以及主机和 JTAG 检查。
- 使用全局计时器校准测试窗口。板测范围及缺口见[测试及证据](docs/validation.zh-CN.md)。
