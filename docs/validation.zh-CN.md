# 测试及证据

[English](validation.md) · **简体中文**

## 0.3.0 验收与复现

使用 FPGAFlow 1.5 时，先按[产品手册](product-guide.zh-CN.md)检查验收范围。下表给出当前版本的验证方法。实际结果由本次工程的运行档案确定。

| 阶段 | 验收对象 | 不覆盖的范围 |
|---|---|---|
| host | 核心标识、寄存器偏移、采样率、参考分频和双语文档 | RTL 行为、布局布线 |
| sim | XSim 的 21 种串行配置、AXI4-Lite、保持型音源前端，另含 GCC 驱动测试与 Yosys 队列有界检查 | 板级时序、模拟性能、无界证明 |
| product_guides | 独立的中英文 PDF | 最终工程审签 |
| release | Vivado 封装标识、源文件一致性、硬件和软件包 | 实板与整机验收 |

### 单独复现参考板测试

使用 Vivado 和 Vitis 2025.2.1、Digilent Zybo Z7-20 板卡文件 1.2。归档已有构建结果后在仓库根目录运行。最后一步经 JTAG 重置整板并在 J5 短时输出双音，先降低外接设备音量。将 USB_SERIAL 替换为不含 JTAG 通道后缀的设备序列号。

```sh
python3 tools/check.py
vivado -mode batch -source tools/build.tcl
vitis -s tools/ea_platform.py
vitis -s tools/ea_app.py
python3 tools/board.py USB_SERIAL
```

确认脚本成功退出并打印 `EA_JTAG_PASS`。归档新生成的镜像、硬件导出、应用摘要及板测日志。将本次测量与下列历史记录分开保存。

## 0.2.0 输入前端与整机验证

2026-12-14，验证保持型音源前端。100 MHz 保持型音源经 192 kHz 加权积分和 FIR 降采样，输出 48 kHz、24 位双声道 PCM，I²S 使用 32 位槽。

| 检查 | 结果 |
|---|---|
| 自动回归 | 21 种串行配置、AXI4-Lite、Codec 主机测试、FIFO 有界证明和前端仿真通过 |
| 独立整数模型 | 625 万个输入时钟，3000 帧左右声道逐位一致，包含正负满幅反转 |
| I²S 引脚级仿真 | 16 位和 24 位各 24000 帧，解码后与相应位宽监听数据一致 |

未测量 J5 模拟回环、THD+N 或动态范围。

## 0.1.0 独立 IP 基线

2026-12-13，Zybo Z7-20，Vivado / Vitis 2025.2.1，独立设计 ea_system_wrapper。以下结果对应同一份布线后的 bitstream 以及基于同版 XSA 重新生成的 BSP 和应用。

## 主机和 RTL

运行 `python3 tools/check.py`。通过条件为进程成功且输出 EA_CHECK_OK。仿真将外部 12.288 MHz 作为基准，分别测试 7 个采样率与 3 个字长、槽宽组合。测试台在引脚上升沿重新组装数据，检查一位延迟、左右顺序、槽宽、补零、静音和回环。还检查监听背压、队列溢出和发送欠流。AXI4-Lite 使用独立测试台。

```sh
cbmc software/ssm2603.c tests/codec.c -Isoftware --unwind 12 --unwinding-assertions
vivado -mode batch -source tools/clocks.tcl
```

Codec 主机测试遍历采样率和输入路径，检查启动顺序、非法配置和 I²C 注入失败。CBMC 6.11.0 在上述展开范围内通过。FIFO 使用 Yosys SAT，深度 4，时间步 12，检查复位、占用量转移与背压保持。两种时钟方案分别完成独立综合和布线。这些检查没有覆盖所有跨时钟相位和所有状态的无界证明。

## 独立工程布线结果

| 项目 | 结果 |
|---|---:|
| Setup WNS / TNS | +1.313 / 0 ns |
| Hold WHS / THS | +0.224 / 0 ns |
| 最小脉宽裕量 | +3.000 ns |
| TX 最小 setup / hold | +145.873 / +151.300 ns |
| RX 最小 setup / hold | +120.536 / +163.988 ns |
| 3 组 bus skew 裕量 | +4.277、+4.765、+4.178 ns |
| 无时钟端点 / 内部未约束端点 | 0 / 0 |
| CDC-3 / CDC-9 | 8 / 2，Info |
| CDC-6 / CDC-15 | 1 / 114，Warning |
| CDC Critical / DRC Error | 0 / 0 |
| DPIP-1 / DPOP-1 / DPOP-2 | 4 / 2 / 2，Warning |
| LUT / FF / BRAM / DSP | 1241 / 2443 / 0 / 2 |
| BUFG / PLL | 4 / 2 |

CDC-6 涉及独立的多位使能与模式控制，切换时需考虑分开同步可能造成的瞬态。CDC-15 为受请求、应答控制的邮箱数据路径，需结合握手、保持时间及 max_delay 和 bus_skew 检查。DSP 警告涉及乘法器流水级。check_timing 报告 3 个特殊输出，包括两个转发时钟和静态静音端。TX、RX 数值来自约束模型，未经示波器复核。

## JTAG

| 配置 | 窗口 | 帧 / 播放 / 采集 | 启动 / 窗口错误 |
|---|---:|---:|---:|
| PL 串行回环 | 2 s | 96001 / 96001 / 96001 | 0 / 0 |
| SSM2603 线路输入与双音播放 | 10 s | 480000 / 480000 / 480000 | 0 / 0 |

测试信号左侧 1 kHz、右侧 2 kHz，数字回环峰值分别为 524288、262144。Codec 初始化和最终静音均成功。线路输入无回接，RX 数量只说明采集时序运行。峰值为累计值，后续线路模式读到相同数值不能证明模拟通道正确。

首次使用 BSP usleep 得到 479520 帧。BSP 先将每微秒计数取整到 333，再乘以请求的微秒数，使窗口缩短约 10 ms。改用 Cortex-A9 全局计时器，CPU 配置 666666687 Hz，预分频因子 1。10 秒目标为 3333333435 个 tick，观察到结束超出 13 个 tick。门限为预期帧数 ±2 帧。该试验核实板内两条时间基准的比例，绝对频偏须以独立仪表测量。

| 产物 | SHA-256 |
|---|---|
| ea_system_wrapper.bit | `b2d0ea128e6e4bc45a191f6274fd5744088d0fd8c96b7e547607d456ba70425f` |
| audio.xsa | `1ccfa22c5fb3626966ce945b4186a81e9e996e39f5ac60a311519e5fb2a1b1c8` |
| audio_demo.elf | `2736d8f53b4c0468ce588bd422f2edb326fff3ef806524a33e3690664188468e` |

## 后续模拟验收

使用立体声线连接 J5 到 J7，先关断旁路，选择线路输入并降低耳机增益。记录每窗口原始 PCM，分别测试单声道激励、双音、静音和扫频，计算声道顺序、削波、频率、增益差、串扰和互相关延迟。J6 麦克风单独验收。长时间运行需核实错误增量、复位恢复、温漂和路由切换。当前没有这些项目的通过记录。
