# Intel Arc 130V (Lunar Lake Xe2_LPG) macOS 驱动开发历程

- **上游项目**：[`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver)（基线 `0.1.7` / `990b650`）
- **开发分支**：[`yuanshuai2017/intel-gpu-macos-driver` (`lnl-130v`)](https://github.com/yuanshuai2017/intel-gpu-macos-driver/tree/lnl-130v)
- **目标硬件**：H3C MegaBook 14 — Intel Core Ultra 5 228V / Arc 130V (`8086:64a0`, Rev `0x04`) / EDO 14" 2.8K 120Hz OLED
- **原则**：BMG（Arc B580 等独显）路径 100% 零回归，每次提交均通过 `python tools/parity/devices.py`（`0 problem(s)`）。

---

## 一、提交时间线（`lnl-130v` 分支，14 个核心 Commit）

| Commit | 里程碑 | 核心内容 | 实机验证结果 |
|---|---|---|---|
| `5485bab` | **M0–M1** | `XeProbe` 兼容集成显卡未初始化 GSM DRAM 噪声 | XeProbe 阶段 1–5 全通：识别 GMD_ID 20.04 / 20.00 / Display 20.00，GuC READY，引擎写入回读 PASS |
| `be0cd47`..`1dcd1c0` | CI | 添加 macOS 26 GitHub Actions 编译工作流 | CI 可独立构建 LNL kext |
| `403f068` | **M2** | 集成显卡系统内存后端（页表/LRC/GuC UM 队列）、LMEMBAR Stolen 管理器、`-intelxe_allow_lnl` 开关 | `IntelXe.kext` 实机拉起 GuC `70.72.1` 与 SLPC |
| `cb9387e` | Tests | 更新 LNL testerBootArg 与 GOP 4MB 对齐 host 测试 | host 单测全通 |
| `094f583` | **M3** | 系统内存 BO 的 WC/WB CPU 映射、32 项 Xe2 PAT 表、LNL L3 刷新调优与 SLPC 下限 | Vulkan ANV 实测 **1880 GFLOPS FP32 FMA**、`177.1 GB/s` compute、`55.2 GB/s` copy |
| `6582525` | **M6** | `IntelXeFB` LNL adopt-only GOP 模式、SLPC RPn 下限、`NMXAccel` LNL 设备匹配 | 首次点亮 Metal 3 桌面毛玻璃 |
| `26ff76f` | **M7** | `NVMTLDriver` 集成显卡统一内存开关（`g_integrated`、跳过独显 VRAM 墙与驱逐） | `hasUnifiedMemory = YES`，Metal 3 正常运行 |
| `e30886e` | UI v1 | 修复 `xeDispVramAlloc` 检查 `isDgfx` | 桌面成功加速（但初始为 19 MB 显存 + CPU 拷贝翻页） |
| `daae8ab` | **UI v2** | 零拷贝系统内存硬件翻页、10-bit 硬件 Pipe Gamma、16 GB 统一显存报告 | `VRAM = 16384 MB`、`scanout_copies = 0`、`nmxaccel_flips = 1239+`、`gamma_loads = 35+` |
| `9a1dd10` | **UI v2** | 将 `Wa_22019338487`（每 63 次写 GSM 刷新 `0x380d8c`）下沉到 `IntelXeFB::pteW()` 覆盖全部 GSM 写路径 | Release `-O2` `NVMTLDriver` 下 `0` CAT / `0` TDR / `0` 错帧 |
| `d7c2b4c` | **UI v3** | 适配 Xe2_LPD `AUX A = 0x16fa10` + PICA 电源域 `0x16fe04` 读出 256 字节 OLED EDID；修复 LNL `CDCLK_CTL` fallback (`652800 kHz`) 与 Scaler 高度上限 (`2400`) | 首次读出完整 EDO `EE00QBA62.A` (`0x148f:0x1428`) EDID |
| `fcc0401` | **UI v4** | `kIOConnectionBuiltIn` 内建屏标志、eDP DSC 链路带宽放宽（`749721 kHz`）、DisplayID 2.0 → 1.3 镜像（120/60 Hz LRR）、`0xFD minV` 放宽至 59 Hz、禁用慢速非 HiDPI `PS_CTRL` 模式 | **完美识别内建 `Color LCD`**，76 个模式（`1440×900` / `1680×1050` / `1920×1200` 等全档位 HiDPI + 120/60 Hz LRR 正常切换） |
| `fc22b0b` | **HybridPM** | 为 `kernel/HybridPM/HybridPM.cpp` 加入 Lunar Lake `0xBD` 支持（`pScale = 86957`, `eScale = 0`）与 `_rdmsr_carefully` 安全 MSR 读取 | `route=1, enabled=1`，P 核从 `1.53 GHz` 解锁至 `2.5–4.03 GHz`，桌面拖窗口从 `36–40 FPS` 升至 **`61 FPS`** |

---

## 二、攻克的关键硬件坑位记录

1. **Xe2_LPD（Display 20.00）eDP AUX 寄存器重映射**：
   - 旧世代/BMG 的 `AUX A` 在 `0x64010`，在 Lunar Lake 上全零无响应；
   - 对照 Linux `intel_dp_aux_regs.h` 与 `intel_display_power_well.c`，确认 Xe2_LPD 将 `AUX A` 移至 **`0x16fa10`**（`AUX B = 0x16fc10`），且需先确认 PICA 电源域 **`XE2LPD_PICA_PW_CTL (0x16fe04)`** 上电后，一次读出完整 256 字节 EDID。
2. **eDP DSC 面板像素时钟超限被拒（`CLOCK_HIGH`）**：
   - 面板原始模式为 `2880×1800 @ 120 Hz`（`749,722 kHz`）与 `60 Hz` LRR（`vtotal=3840`, 同样 `749,722 kHz`），超过未压缩 HBR2×4 上限 `576,000 kHz`；
   - 检测到已采用的 GOP 像素时钟超过未压缩链路预算时（说明固件已启用 DSC），放宽验证预算至 `810,000 kHz × 4`，使 120 Hz 和 60 Hz 两个 EDID 模式全部通过。
3. **macOS CoreDisplay 不解析 DisplayID 2.0 Type VII 导致 HiDPI 与 60 Hz 缺失**：
   - 面板 Block 0 DTD #1 为空、真实时序写在 DisplayID 2.0 扩展块且 `0xFD minV=120`；
   - 将 120 Hz + 60 Hz LRR 时序镜像为 DisplayID 1.3 扩展块、放宽 `0xFD minV` 至 59 Hz 并发布 `IOFBScalerInfo (up+downscale)` 后，系统设置完整出现原生苹果风格大图标 HiDPI 档位与 120/60 Hz 刷新率选项。
4. **Lunar Lake `X86_BUG_MONITOR` 与 XCPM HWP 单位错配**：
   - `idlehalt=0` 是绕过 Lunar Lake `MONITOR/MWAIT` 唤醒丢信号导致开机卡死的必需参数，且 `hpmstat` 证实待机 CPU 功率仅 `0.2 W`；
   - XCPM 默认按 100 MHz/unit 写死 `IA32_HWP_REQUEST.desired`，将 228V 锁死在 `1.2–1.7 GHz`；启用带 `HYBRID_SCALING_FACTOR_LNL = 86957` 的 `HybridPM.kext` 后立即解锁。
