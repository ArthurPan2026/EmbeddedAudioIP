# 版本记录

[English](CHANGELOG.md) · **简体中文**

## 0.2.0（2026-12-14）

- 新增 `ea_held_pcm` 输入前端，支持加权积分、191 抽头 FIR 降采样、直流阻断、饱和保护和可选的立体声起音缓冲。
- Vivado 压缩包包含 `ip/adapters/ea_held_pcm.sv`。需要时单独加入设计，原有 IP 的 VLNV、coreRevision 和寄存器保持不变。
- 新增前端仿真和 GBA-Zynq7020 实板记录，详见[测试及证据](docs/validation.zh-CN.md)。

## 0.1.0

- 实现 Verilog 和 SystemVerilog 音频数据通路、I²S 全双工接口、独立 PCM 监听队列和 AXI4-Lite 统计。
- 增加 Vivado IP 封装、Zybo Z7-20 参考工程、SSM2603 驱动以及主机和 JTAG 检查。
- 使用全局计时器校准测试窗口。板测范围及缺口见[测试及证据](docs/validation.zh-CN.md)。
- 已在 GBA-Zynq7020 完成 48 kHz、16 位播放和四档 HDMI 模式的 JTAG 回归。
