# Lunar Lake (Arc 130V) GPU 频率 (`req 1850 / act 600 MHz`) 与限频标志 (`0x11001100`) 专项排查报告

> **写给后续接手（包括 macOS 端 Antigravity Agent）的重要结论**：  
> **不要再在 `HybridPM` / `PL1=12W` / `0x11001100` / “核显只有 600 MHz” 上重复排查或反复改功耗代码！**  
> 本报告汇总了 macOS 与原生 Windows 11 实测对比数据，已明确证伪“黑苹果功耗锁死 600 MHz 导致桌面卡顿”的假设。

---

## 1. 一句话结论

1. **桌面轻载下核显跑 `550–650 MHz`、同时亮起 `PL4|other=0x1000` (`0x11001100`) 和 CPU `OTHER` (`0x01000100`)，是 Lunar Lake 平台固件的正常行为，不是黑苹果驱动 Bug。** 原生 Windows 11 下 HWiNFO64 的同名限频位 **100% 完全一致**，且 Windows 桌面拖窗时核显实际频率更低（`350–800 MHz`，平均 `413.2 MHz`）。
2. **`req 1850 MHz` vs `act 600 MHz` 是两个不同含义的寄存器**：`req` 只是 GuC SLPC（及 `disp_boost`）发出的请求目标上限；`act` 才是 PCODE 根据能效与电流预算实际批出的硬件频率；Windows HWiNFO 默认只展示后者，所以 macOS 日志才显得“喊到 1850 只给 600”。
3. **手动解锁 `MSR 0x610` 和 `00:04.0` MMIO `0x59A0` 到 `PL1=20W / PL2=30W` 已实测无效**：频率依然 `600 MHz`、`0x11001100` / `0x01000100` 不灭、拖窗帧率无变化。
4. **真正的桌面性能瓶颈是图形栈内存带宽与跨进程拷贝，而不是 600 MHz 主频**：打开 **统一内存 `surfvram=2` + M4 系统内存 Flat CCS (`sys_flat_ccs=2`)** 后，在核显仍只跑 `550–650 MHz`（GT 仅 `0.7–1.6 W`）的前提下，120 Hz 屏拖窗帧率直接从 **`~46 FPS` 飙升到 `~111.4 FPS`（2.43× 提升）**。

---

## 2. 为什么有两个频率指标（`req` vs `act`），以及与 Windows 的口径差异

### 2.1 macOS `debug.intelxe.sensors` 的两个寄存器

见源码 [IntelXe.cpp](file:///d:/intel-xe2-arc130V-hackintosh/intel-gpu-macos-driver/kernel/IntelXe/IntelXe.cpp#L443) 与 [xe_sensors.h](file:///d:/intel-xe2-arc130V-hackintosh/intel-gpu-macos-driver/kernel/IntelXe/xe_sensors.h#L26-L47)：

| 指标 | 读取寄存器 | 位域与解码公式 | 含义与实测特征 |
|---|---|---|---|
| **`req`** (请求频率) | `GEN6_RPNSWREQ` (`0xa008`) | bits `[31:23]` × `50/3 MHz` (~16.67 MHz 步进) | **GuC SLPC 请求目标频率**。驱动默认开着 `disp_boost`（交互时将 SLPC 下限临时提到 `RP0 = 1850 MHz`），因此一拖窗口就会直接喊到 `1850 MHz`。 |
| **`act`** (实际频率) | `MTL_MIRROR_TARGET_WP1` (`0xc60`) | bits `[8:0]` (CAGF) × `50/3 MHz` | **PCODE 硬件实际裁决输出的工作频率**。在 Lunar Lake 上按 **`50 MHz`** 整数倍步进（`450 / 500 / 550 / 600 / 650 / 750 / 800 / 900 / 950 MHz`）。休眠/RC6 时为 `0`。 |
| **`RP0 / RPn`** | `MTL_RP_STATE_CAP` (`0x138000`) | bits `[8:0]` / `[24:16]` × `50/3 MHz` | 硬件最高/最低能力标称：`RP0 = 1850 MHz`，`RPn = 100 MHz`。 |

### 2.2 为什么 Windows HWiNFO 看起来“指标不一样”

1. **HWiNFO64 只显示实际频率，没有单独显示 `req = 1850 MHz` 这一列**：你在 HWiNFO 的 `iGPU [#0]`（HWiNFO 误标为 `Intel Arc 140V`）看到的 `GPU 频率` 仅对应 macOS 的 **`act`**。
2. **HWiNFO 不同区块的功耗读数口径也不同**：同一份 HWiNFO 截图中，`CPU [#0]: Enhanced` 里的 `CPU GT 核心功率` 为 `0.189 W`（最低 `0.010 W`），而下方 `iGPU [#0]` 区域的 `IGPU 功率` 却显示 `9.157 W`（最低 `5.485 W`，最高 `14.686 W`）——这属于 HWiNFO 对 LNL 传感器芯片级功耗汇总口径的差异，而 macOS 的 `hpmstat` 直接读 RAPL PP1（GT 域），轻载拖窗为 `0.7–1.8 W`。

---

## 3. macOS vs 原生 Windows 11 实测铁证对比

**测试平台**：H3C MegaBook 14，Intel Core Ultra 5 228V（`model 0xBD`），Arc 130V（`8086:64a0`），32 GB LPDDR5X，2880×1800 @ 120 Hz OLED，插电 AC。

| 观测项目 | 原生 Windows 11 (HWiNFO64 实拍) | macOS 基线 (`12W/25W`, 无 CCS) | macOS 解锁 `PL1=20W / PL2=30W` 实验 | macOS 终态 (`surfvram=2 + M4 Flat CCS=2`) |
|---|---|---|---|---|
| **PL1 / PL2 功耗墙** | **静态 & 动态均为 `12.0 W / 25.0 W`** | `MSR 0x610` & `00:04.0 59A0`: `12.0 W / 25.0 W` (`lock=0`) | 双双成功写入 **`20.0 W / 30.0 W`** (`lock=0`) | 保持原厂 **`12.0 W / 25.0 W`** |
| **PL4 上限** | — | `MSR 0x601` & `00:04.0 59B0`: `40.0 W` (`lock=0`) | `40.0 W` (`lock=0`) | `40.0 W` (`lock=0`) |
| **CPU IA 限频标志** | `IA: 电气设计点/其他 (ICCmax、PL4、SVID...)`: **是 (100%)** | `MSR 0x64F = 0x01000100` (`OTHER` 常亮) | **仍是 `0x01000100`（未消除）** | `OTHER` 常亮 |
| **GT 限频位 (Bit 8)** | `GT: Max VR Voltage, ICCmax, PL4`: **是 (100%)** | `0x1381a8 / 0x6B0`: bit 8 (`PL4`) | **仍常亮（未消除）** | bit 8 (`PL4`) |
| **GT 限频位 (Bit 12)** | `GT: Inefficient Operation`: **是 (100%)** | `0x1381a8 / 0x6B0`: bit 12 (`other=0x1000`) | **仍常亮（未消除）** | bit 12 (`other=0x1000`) |
| **Ring 限频标志** | `Ring Limit Reasons`: **全否 (0%)** | `MSR 0x6B1 = 0x00000000` | `0x00000000` | `0x00000000` |
| **拖窗/轻载 GPU `act`** | **`350.0 MHz`**（min `100` / max **`800.0`** / avg **`413.2 MHz`**，D3D max `72.1%`） | `550–600 MHz`（`req 1850 MHz`）<br>*无 HybridPM 时偶见 `950 MHz`* | **`600 MHz`（纹丝不动）** | **`550–650 MHz`**（`req 1850 MHz`） |
| **整包功耗 / 温度** | 包功耗 `9.0 W`（最低 `6.7 W`）/ `52 °C` | `9.8–11.5 W` (GT `1.8 W`) / `54–55 °C` | `9.5–11.3 W` (GT `1.6–1.8 W`) / `54–55 °C` | **`6.8–10.3 W`** (GT `0.7–1.6 W`) / **`47–49 °C`** |
| **120 Hz 拖窗实测表现** | 丝滑 120 Hz | **~46 FPS** (`551 flips / 12s`) | 无明显变化 | **`~111.4 FPS` (`1337 flips / 12s`, 0 掉帧)** |

> *注：关于 `0x1000`（`GT: Inefficient Operation`），Intel PCU 在轻载判断拉高频率/电压的每瓦性能不划算时会主动置位该标志，这是正常能效策略，并非硬件卡死。*

---

## 4. 关键历史实验记录与“尚未测透的边界”（防误判）

为了保证后续工作不留信息盲区，下面列出全部已经测清与**明确尚未测试**的边界：

1. **为什么之前 `PL1=20W / PL2=30W` 实验证明不是 PL1/PL2 问题？**
   - 日志 `test_pl_unlock_20261203_110843.txt` 中，`HybridPM.kext` 成功映射了 `MCHBAR (00:00.0 phys=0xfedc0000)`、`THERM (00:04.0 did=0x641d phys=0x20132c0000)`、`TPMI (00:0a.0 did=0x647d phys=0x2013300000)`，并将 `MSR 0x610`、MCHBAR `59A0` 与 `00:04.0 59A0` 同步从 `12W/25W` 改写为 `20W/30W`；此时 `59B0`（PL4）= `40W`、`5998` = `0x806400000006006f`（TjMax 100 °C）、温度仅 `54 °C`。然而核显依旧跑 `600 MHz`，说明根本不是 PL1/PL2 顶到了墙（当时整包也只用了 `9.5–11.3 W`，根本没撞上 `12 W` 墙）。
2. **`slpc_max` 阶梯压频现象（供参考，不建议当主线）**：
   - 在同一份日志 `test_pl_unlock_20261203_110843.txt` 的 Phase 3 中：
     - `slpc_max=1100` → `req 1100 MHz` → `act 450 MHz` (`0x11001100`)
     - `slpc_max=1400` → `req 1400 MHz` → `act 550–600 MHz` (`0x11001100`)
     - `slpc_max=0`    → `req 1850 MHz` → `act 600 MHz` (`0x11001100`)
   - 同时早期的 `perf_diag_20261203_071101.txt`（未装 `HybridPM`、CPU 跑在 `1.53 GHz`）里，`slpc_min=1850` 时 `act` 曾达到 `750–950 MHz`、`req 950 -> act 950`。
   - **解读**：硬件在当前工作点并没有死锁在一个绝对 MHz 墙上，而是由 PCODE 按当前热/电/能效裕量（`0x11001100`）动态缩放；并且 `00:0a.0 TPMI (8086:647D)` 内有 Lunar Lake 新一代 RAPL/EDP 表当时仅扫出了基址尚未 dump。
3. **明确未测试项（重负载 GPU 极限频率）**：
   - Windows HWiNFO 与 macOS 对比均是在 **桌面交互/拖窗（GT `0.7–1.8 W`）** 下测的，**两边都没有跑纯 3D/计算重负载烤机同时抓实时 `act`**。
   - 不过 macOS 下重计算和内存带宽已经验过能力：`clbench` 测得 **1880 GFLOPS FP32**（`m3_test_20261202_164602.txt`，128 MB compute copy `177.1 GB/s`），`mtl_tests bw` 峰值 **128.8 GB/s**。
   - 若未来确需验证重负载下 `act` 能否冲上 `1000–1850 MHz`，只需在 macOS 下持续跑 GPU 压测（如大矩阵循环 / 3D 渲染）并在另一终端运行：
     ```bash
     for i in $(seq 1 10); do sysctl -n debug.intelxe.sensors; sleep 0.5; done
     ```
     对照 Windows 3DMark/FurMark 下的 HWiNFO `GPU 频率` 即可，无需猜想。

---

## 5. 给 macOS 端开发的明确指引

1. **停止重复动作**：不要再试图“解除 600 MHz 锁频”、不要修改 `HybridPM` 去强行超功耗墙（上游 PR `pr/hybridpm-lnl` 已刻意保持只做 `0xBD` HWP 支持 + 零干预原厂功耗）。
2. **已验证的正确方向**：桌面体验的决定性飞跃来自 **`surfvram=2` + M4 Flat CCS（`sys_flat_ccs=2`）**，现已实现 **111.4 FPS / 0 CAT / 0 page fault / 低功耗低温**。
3. **接下来的高价值研发清单**（详见 `HANDOFF-lnl-macos-next.md`）：
   - **P0**：eDP OLED 背光亮度调节（先只读探测 DPCD `0x700..0x72F` 确认 DPCD 还是 PWM）
   - **P0**：Display 20.00 硬件鼠标光标（Cursor Plane）
   - **P1**：M5 Media GT（GSC + HuC 二次认证 + VideoToolbox 硬件视频解码）
   - **P1**：完整 `xe2lpd` modeset / Type-C 外接显示 / S0ix 睡眠唤醒 + Flat CCS 休眠保存恢复
