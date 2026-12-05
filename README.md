# H3C MegaBook 14 Hackintosh (Intel Core Ultra 5 228V / Arc 130V Lunar Lake)

> **macOS 26.7.3 Tahoe (`Darwin 25.6.0`)** on **H3C MegaBook 14 (Lunar Lake Xe2_LPG)** — 含自研/适配的 **Intel Arc 130V (`8086:64a0`) Metal 3 核显驱动**、**Xe2_LPD 2.8K 120Hz OLED 内建屏 HiDPI 驱动** 与 **Lunar Lake (`0xBD`) HybridPM 大小核调频插件**。

⚠️ **重要声明**：
- 本仓库中的 [`EFI/OC/config.plist`](EFI/OC/config.plist) 已脱敏 `MLB` / `ROM` / `SystemSerialNumber` / `SystemUUID`，**使用前请务必用 GenSMBIOS 重新生成你自己的三码（`MacBookPro16,2`）**。
- Lunar Lake 核显驱动仍在积极开发中，建议先放到 **U 盘 EFI** 测试，不要直接覆盖原有可启动 EFI。

---

## 1. 硬件配置

| 部件 | 规格 | 当前状态 |
|---|---|---|
| **机型** | H3C MegaBook 14 | 正常启动 macOS 26.7.3 Tahoe |
| **CPU** | Intel Core Ultra 5 228V（Lunar Lake `0xBD`，4P Lion Cove + 4 LP-E Skymont） | ✅ 已通过自适配 `HybridPM.kext` 解除 XCPM 锁频（P 核峰值 4.03 GHz） |
| **核显** | Intel Arc 130V（`8086:64a0`，Xe2_LPG `20.04` / Display `20.00`） | ✅ Metal 3 + 16 GB 统一显存 + 零拷贝硬件翻页 + 10-bit 硬件 Gamma（性能持续优化中） |
| **内存** | 32 GB LPDDR5X-8533（统一内存） | ✅ 正常 |
| **内建屏幕** | 14" EDO OLED `EE00QBA62.A`（`0x148f:0x1428`，`2880×1800 @ 120/60 Hz` eDP DSC） | ✅ 识别为内建 `Color LCD`，支持 120/60 Hz LRR 切换与全档位 Retina HiDPI |
| **电池与电源** | `VirtualSMC` + `SMCBatteryManager` + `ECEnabler` | ✅ 电量/充放电状态正常 |
| **板载音频** | Intel Lunar Lake-M (`8086:a828`) + Realtek ALC897（四扬声器 `0x14+0x15` + 内置麦 `0x12`，无 3.5mm 口） | ✅ 定制 `AppleALC.kext`（原生 `0xA828` + Layout `26` 内置原厂 APO EQ / Layout `25` 平直）+ `SimpleHDA.kext` + `alctcsel=1`，四扬声器与内置麦正常（见 [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)） |
| **键盘** | `VoodooPS2Controller` | ✅ 正常 |
| **触控板** | `VoodooI2C` + `VoodooI2CHID` | ⚠️ 基础指针可用；多指手势与按压组合待修（外接鼠标正常） |
| **USB / 拓展坞** | `USBToolBox` + `UTBMap` | ✅ 正常 |
| **Wi-Fi** | Intel BE200 | ❌ 暂不支持（需外接网卡/共享网络） |
| **视频硬解 (Media GT)** | Xe2_LPM `20.00`（GSC + HuC + VideoToolbox） | 🚧 规划中（M5） |
| **睡眠唤醒 / 背光** | — | 🚧 待完善 |

---

## 2. 驱动开发项目与核心成果

本机的 **Intel Arc 130V（Lunar Lake）GPU 驱动与 HybridPM** 基于上游 [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) 开发，全部源码托管在独立驱动仓库分支：

- **驱动源码仓库**：[`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver) — 分支 **`lnl-130v`**（当前基线 `fc22b0b`）
- **开发历程与提交详解**：见 [`docs/DRIVER_DEV_LOG.md`](docs/DRIVER_DEV_LOG.md)
- **板载声卡定制说明**：见 [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)（补丁源码分支：[`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC) `h3c-megabook14-lnl`）
- **性能实测与瓶颈分析**：见 [`docs/PERFORMANCE_ANALYSIS.md`](docs/PERFORMANCE_ANALYSIS.md)
- **下一阶段开发交接**：见 [`docs/HANDOFF-lnl-perf-and-m4.md`](docs/HANDOFF-lnl-perf-and-m4.md)

### 已验证的核心里程碑（Arc 130V `8086:64a0`）

- **M0–M3（计算与 Vulkan ANV）**：`XeProbe` 1–5 阶段全通、`IntelXe.kext` GuC `70.72.1` + SLPC 启动，Vulkan ANV 实测 **1880 GFLOPS FP32 FMA**、`177.1 GB/s` compute 带宽、`55.2 GB/s` `vkCmdCopyBuffer`。
- **桌面 Metal 3 加速（v2, `9a1dd10`）**：
  - 正确报告 **16384 MB（16 GB）统一显存**；
  - 打通**零拷贝系统内存硬件翻页**（`nmxaccel_flips = 4944`, `flip_refused = 0`, `scanout_copies = 0`）；
  - 打通 **10-bit 硬件 Pipe Gamma**（`gamma_loads = 126`, `gamma_fail = 0`）；
  - `IntelXeFB::pteW()` 内置 `Wa_22019338487`（每 63 次 GSM 写入刷新一次）；
  - 稳定性：**0 CAT error、0 TDR、0 GuC/GT reset、0 page fault**，`mtl_props` / `mtl_smoke` / `mtl_cube_read` 全部 0 错像素。
- **Xe2_LPD 内建 OLED 屏完整显示栈（v3–v4, `d7c2b4c`..`fcc0401`）**：
  - 适配 Xe2_LPD（Display `20.00`）重映射的 **`AUX A = 0x16fa10`** 与 PICA 电源域 **`0x16fe04`**，成功读出完整 256 字节面板 EDID；
  - 支持 eDP DSC 链路预算放宽、DisplayID 2.0 → 1.3 镜像、LRR 120/60 Hz 切换、`kIOConnectionBuiltIn` 内建屏标识与全档位 Retina HiDPI（76 个 CoreDisplay 模式，含 `1440×900` / `1680×1050` / `1800×1124` / `1920×1200` @ 120 & 60 Hz）。
- **Lunar Lake (`0xBD`) 大小核电源修复（`fc22b0b`）**：
  - 为仓库内 `HybridPM.kext` 适配 Lunar Lake `0xBD`（Lion Cove P 核 HWP 系数 `86957`，Skymont LP-E 核 `100000`，`_rdmsr_carefully` 安全读保护）；
  - 实测 `WindowServer` 频率从 `1.53 GHz` 提升至 `2.53 GHz`（P 核峰值 `4.03 GHz`），桌面拖窗口实测翻页率从 `36–40 FPS` 提升至 **`61 FPS`**（`+65%`）。

---

## 3. 仓库目录结构

```text
H3C-MegaBook-Hackintosh/
├── EFI/                      # OpenCore EFI（已含 IntelXe.kext + HybridPM.kext，SMBIOS 已脱敏）
├── kexts-and-tools/          # /Library/Extensions 图形栈 kext（IntelXeFB/NMXAccel/NMXAGDC）及诊断工具
├── scripts/                  # macOS 安装、卸载、HiDPI、性能采样与 HybridPM 测试脚本
└── docs/                     # 驱动开发日志、性能分析报告与下一步开发交接文档
```

> **关于用户态 Metal/Vulkan 库（`payload.tar`）**：由于 `NVMTLDriverLib.bundle` 内含 `libLLVM.dylib`（145 MB），超过 GitHub 单文件 100 MB 限制，故未直接提交至 Git 仓库，请从驱动仓库 [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)（`lnl-130v` 分支）编译，或从本仓库 GitHub Releases 获取完整 `payload.tar`。详情见 [`kexts-and-tools/README.md`](kexts-and-tools/README.md)。

---

## 4. 关键引导参数与安装步骤

当前验证稳定的 `boot-args`：
```text
-v debug=0x100 keepsyms=1 revpatch=sbvmm idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1
```
- `idlehalt=0 tlbto_us=0`：Lunar Lake（`X86_BUG_MONITOR`）防开机卡死必需；实测 `hpmstat` 待机 IA 核心功耗仅 `0.2 W`，不会烧电。
- `Kernel -> Quirks -> LapicKernelPanic = true`，`Booter -> Quirks -> ResizeAppleGpuBars = -1`，`WhateverGreen.kext = Disabled`。

### 安装图形栈（macOS 端）
1. 用本仓库 `EFI/`（填入你自己的三码后）放入 U 盘启动进 macOS；
2. 将 `scripts/` 与构建好的 `payload.tar` 放到同一目录（如 `/Volumes/Untitled/lnl_ui/`），在终端执行：
   ```bash
   sudo sh install_lnl_ui.sh
   sudo sh hidpi_lnl.sh --install
   ```
3. 重启后等待 25 秒（`HybridPM` 开机 20 秒后启用），可执行诊断脚本验证：
   ```bash
   sh test_ui_accel.sh
   sh test_hybridpm.sh
   sh perf_diag.sh
   ```

---

## 5. 当前已知问题与路线图

详见 [`docs/HANDOFF-lnl-perf-and-m4.md`](docs/HANDOFF-lnl-perf-and-m4.md)：

1. **阶段 1（最高优先）**：为 Lunar Lake 统一内存打通 `surfvram` 跨进程 IOSurface 零拷贝（消除 Safari 滚动时的双重拷贝与 3,885 次 TLB 刷新毛刺），同时读取 `GT_PERF_LIMIT_REASONS (0x1381a8)` 和 `XE2_FLAT_CCS_ENABLE`。
2. **阶段 2（M4）**：实现 Lunar Lake 系统内存 **Flat CCS 硬件无损压缩**（`NVMTL_IGPU_CCS=1`），降低 2.8K/3.3K 高刷与液态玻璃 40%–60% 内存带宽占用。
3. **阶段 3（核显 600 MHz 限频与功耗墙）**：基于 `0x1381a8` 排查 Arc 130V 在 `req=1850 MHz` 时 `act` 被压在 `600 MHz` 以及 H3C BIOS 默认 `PL1=12 W` 的根因。
4. **后续**：M5 Media GT（GSC + HuC + VideoToolbox 视频硬解）、硬件鼠标指针、睡眠唤醒/背光、触控板多指修复。

---

## 6. 致谢

- [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) — Intel Xe2 macOS 驱动与 HybridPM 上游项目
- [Acidanthera](https://github.com/acidanthera) — OpenCore、Lilu、VirtualSMC、MacKernelSDK
- [Mesa ANV](https://mesa3d.org/) & Linux `drm/xe` — Xe2_LPG / Xe2_LPD 硬件参考
