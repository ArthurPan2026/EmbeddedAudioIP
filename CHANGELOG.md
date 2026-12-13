# 版本记录

## 0.1.0

- 实现 Verilog 和 SystemVerilog 音频数据通路、I²S 全双工接口、独立 PCM 监听队列和 AXI4-Lite 统计。
- 增加 Vivado IP 封装、Zybo Z7-20 参考工程、SSM2603 驱动以及主机和 JTAG 检查。
- 使用全局计时器校准测试窗口。板测范围及缺口见[测试及证据](docs/validation.md)。
- 已在 GBA-Zynq7020 完成 48 kHz、16 位播放和四档 HDMI 模式的 JTAG 回归。
