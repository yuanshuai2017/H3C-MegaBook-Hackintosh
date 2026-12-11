# H3C MegaBook 14 Hackintosh

**[中文](#中文) | [English](#english)**

> macOS 26.7.3 Tahoe EFI、内核驱动与配套工具，适配 **H3C MegaBook 14（Core Ultra 5 228V / Arc 130V Lunar Lake）**。
>
> ⚠️ **使用前必读**：[`EFI/OC/config.plist`](EFI/OC/config.plist) 已清空真实三码，请务必先用 GenSMBIOS 生成你自己的 `MacBookPro16,2` 三码，并优先在 **U 盘 EFI** 上测试。

---

<a id="中文"></a>

## 中文

### 1. 平台配置与核心版本

| 项目 | 规格 / 版本 |
|---|---|
| **整机机型** | H3C MegaBook 14（`SU V2.0`，Insyde BIOS `V500R001B01D019`） |
| **处理器 / 内存** | Intel Core Ultra 5 228V（Lunar Lake `0xBD`，4P+4LP-E）/ 32 GB LPDDR5X-8533 |
| **系统与引导** | macOS 26.7.3 Tahoe（`Darwin 25.6.0`）· OpenCore `1.0.9`（RELEASE） · SMBIOS `MacBookPro16,2` |
| **驱动版本** | `IntelXe` / `NMXAccel` `0.1.7` · `IntelXeFB`（`d28bed6` / `bafb99f` `kMaxBProg=512` + `rotate v8`）· `HybridPM` `0.1.10` · `AppleALC` `1.9.9` + `SimpleHDA` `1.0.2` · `VoodooUSBPTP` `2.0.0` · `LnlI2CSensors` `v5` · `LnlI2CTouch` `v5.1` · `S0ixStandby` `0.6.22` |

### 2. 硬件支持与已实现功能

| 硬件模块 | 规格 | 已实现功能 |
|---|---|---|
| **CPU 电源管理** | Core Ultra 5 228V | ✅ 大小核自主 HWP 调频、AC/电池自动切档（`epp=64/96`）、闲置 `NPU0` / `OSE0(ISH)` 置 `D3hot` 省电 |
| **核显与编解码** | Intel Arc 130V（`8086:64a0`） | ✅ Metal 3 桌面加速（16 GB 统一显存 + Flat-CCS，MotionMark `1335` 分）、H.264/HEVC/AV1/VP9 全格式硬解（含 Safari 4K）+ HEVC 硬编 |
| **内建 OLED 屏幕** | 14" `2880×1800 @ 120Hz` | ✅ `120/60 Hz` HiDPI、原生 `AppleBacklightDisplay` 线性背光与休眠亮度 100% 恢复（`dsyp`）、`0°/90°/180°/270°` 四向旋转（含竖屏 2× HiDPI）、DMC/DC6 省电（静屏 `4.0 W`） |
| **Type-C 外接显示** | DP Alt Mode | ✅ `60–200 Hz` 原生 Retina 图标 HiDPI 外接输出（`kMaxBProg=512`，实测 `2560×1440@60–200Hz` 5 格 / `1920×1080@75Hz` 4 格）、带坞冷/热启、热插拔与双屏休眠唤醒 |
| **睡眠唤醒** | Intel S0 Deep Idle | ✅ `S0i2.1 + DC9 + GFX0 D3hot`，纯睡眠 `~1.0 W`（`< 2%/h`）、合盖休眠、开盖 `221 ms` 秒醒、电源键短按一键睡眠 |
| **传感器与触摸屏** | `BMI323` / `CM3218` / `GXTP7386` | ✅ 重力自动旋转 + 原生「自动调节亮度」（`v5` 含可调 `als_min_lux=2` 防暗室黑屏）；10 点触控 + 4096 级主动笔（iPad 单指惯性滚动 + 原生 2–5 指手势）；配菜单栏 `MegaBookSensors.app` |
| **声卡与麦克风** | Intel LNL + Realtek ALC897 | ✅ 四扬声器 + 内置麦（Layout `26` 内置原厂 EQ + 开机/睡眠防爆音 EAPD 时序） |
| **键盘与触控板** | 原装磁吸键盘（`0x1c4f:0x0086`） | ✅ `VoodooUSBPTP v2.0.0` 四指手势 + 顶排功能键 + 侧边物理音量键（直连 USB 接口避免重连掉触控板） |
| **无线与蓝牙** | Intel Wi-Fi 7 BE200 | ✅ 原生菜单 Wi-Fi（5GHz 867 Mbps）+ 蓝牙 `2.4.0` 正常使用 |
| **USB / 电池** | LNL XHCI / 电池管理 | ✅ USB/拓展坞、Android USB 网络共享、电量与充放电状态正常 |

### 3. 待实现与已知限制

1. **`S0i2.2` 更深层待机**：受限于原生 `AppleIntelICLUSBXHCI` 与缺少 LNL 雷电4 / USB4 (`TDM0`) 驱动，当前 `S0i2.1 + DC9`（`~1.0 W`）为日常最稳方案。
2. **近期回归与键位微调**：`VoodooUSBPTP v2.0.0` 重启终验、`IntelXeFB-rotate v8` 长时睡眠复测，以及部分顶排特殊键映射（`F1`/`F11`/`F12`/闪电键）。
3. **隔空投送**：`AirportItlwm` 暂不支持 AirDrop / AWDL。

### 4. 快速使用指南

1. **写入 SMBIOS 并制作引导盘**
   - 将仓库中的 [`EFI/`](EFI/) 复制到 U 盘或目标 ESP 分区；
   - 使用 GenSMBIOS 为 `MacBookPro16,2` 生成 `SystemSerialNumber`、`MLB`、`SystemUUID`、`ROM` 并填入 [`EFI/OC/config.plist`](EFI/OC/config.plist) 的 `PlatformInfo -> Generic`。
2. **安装核显与显示运行库（进入 macOS 后执行）**
   - 因 GitHub 限制未直接提交 `139 MB` 的 `air-runtime/libLLVM.dylib`，请先按 [`kexts-and-tools/README.md`](kexts-and-tools/README.md) 从驱动源码仓获取并打包 `payload.tar`，再运行：
     ```bash
     sudo sh scripts/arc130v/install_lnl_ui.sh
     sudo sh scripts/arc130v/one-key-hidpi.sh --on
     ```
   - 如需内建屏四向旋转、竖屏 2× HiDPI、传感器与触控屏菜单栏控制，安装 [`kexts-and-tools/tools/MegaBookSensors.app`](kexts-and-tools/tools/MegaBookSensors.app) 及 [`scripts/sensors/`](scripts/sensors/) 对应脚本（详情见 [`docs/sensors/PROGRESS-sensors-and-rotation.md`](docs/sensors/PROGRESS-sensors-and-rotation.md)）。
3. **恢复板载音频**
   - 双击或终端安装 [`kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg`](kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg) 后重启即可。
4. **验证与日常注意事项**
   - `config.plist` 中已预设验证好的参数（请勿删去 `tlbto_us=0`、`-xcpm_ipi`、`-intelxe_allow_lnl`、`-intelxefb_pipeb nmxheads=1` 等核心项）；
   - 重启后可按需运行 `sh scripts/arc130v/test_ui_accel.sh`、`sh scripts/arc130v/test_lnl_media.sh`、`sh scripts/test_hybridpm.sh` 自检。

### 5. 目录结构、独立源码仓与专题文档

- **目录结构**：[`EFI/`](EFI/)（OpenCore 引导与内核 kext）· [`kexts-and-tools/`](kexts-and-tools/)（系统卷驱动/GPU 插件/HAL 包/工具）· [`scripts/`](scripts/)（安装与诊断脚本）· [`docs/`](docs/)（各模块详细文档与补丁）
- **核显 & HybridPM**：[`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver) · [`yuanshuai2017/universal-macos-hidpi`](https://github.com/yuanshuai2017/universal-macos-hidpi) — [`docs/arc130v/STATUS.md`](docs/arc130v/STATUS.md) · [`PLAN.md`](docs/arc130v/PLAN.md)
- **传感器、触摸屏与旋转**：[`yuanshuai2017/LnlI2CSensors-macOS`](https://github.com/yuanshuai2017/LnlI2CSensors-macOS) — [`docs/sensors/PROGRESS-sensors-and-rotation.md`](docs/sensors/PROGRESS-sensors-and-rotation.md)
- **S0 睡眠唤醒**：[`docs/sleep/STATUS.md`](docs/sleep/STATUS.md) · [`docs/sleep/acpi/`](docs/sleep/acpi/)
- **板载音频 (ALC897)**：[`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC) — [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)
- **磁吸键盘 & 触控板**：[`yuanshuai2017/VoodooUSBPTP`](https://github.com/yuanshuai2017/VoodooUSBPTP) — [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md)
- **BE200 Wi-Fi 7 & 蓝牙**：[`Ersiter/Eric-AirportItlwm`](https://github.com/Ersiter/Eric-AirportItlwm) — [`docs/be200/STATUS.md`](docs/be200/STATUS.md)

---

<a id="english"></a>

## English

> OpenCore EFI, custom kexts, scripts, and docs for **macOS 26.7.3 Tahoe** on **H3C MegaBook 14 (Core Ultra 5 228V / Arc 130V Lunar Lake)**.
>
> ⚠️ **Before Booting**: [`EFI/OC/config.plist`](EFI/OC/config.plist) contains placeholder SMBIOS values. Generate your own `MacBookPro16,2` serial/MLB/UUID/ROM with GenSMBIOS and test on a **USB drive EFI** first.

### 1. System & Driver Versions

| Item | Specification / Version |
|---|---|
| **Laptop** | H3C MegaBook 14 (`SU V2.0`, Insyde BIOS `V500R001B01D019`) |
| **CPU / RAM** | Intel Core Ultra 5 228V (Lunar Lake `0xBD`, 4P+4LP-E) / 32 GB LPDDR5X-8533 |
| **OS & Bootloader** | macOS 26.7.3 Tahoe (`Darwin 25.6.0`) · OpenCore `1.0.9` (RELEASE) · SMBIOS `MacBookPro16,2` |
| **Core Drivers** | `IntelXe` / `NMXAccel` `0.1.7` · `IntelXeFB` (`d28bed6` / `bafb99f` `kMaxBProg=512` + `rotate v8`) · `HybridPM` `0.1.10` · `AppleALC` `1.9.9` + `SimpleHDA` `1.0.2` · `VoodooUSBPTP` `2.0.0` · `LnlI2CSensors` `v5` · `LnlI2CTouch` `v5.1` · `S0ixStandby` `0.6.22` |

### 2. Hardware & Implemented Features

| Subsystem | Hardware | Status & Features |
|---|---|---|
| **CPU Power** | Core Ultra 5 228V | ✅ Per-core HWP, AC/Battery auto-profile (`epp=64/96`), idle `NPU0` / `OSE0(ISH)` `D3hot` power-gating |
| **iGPU & Media** | Intel Arc 130V (`8086:64a0`) | ✅ Metal 3 acceleration (16 GB unified VRAM + Flat-CCS, MotionMark `1335`), H.264/HEVC/AV1/VP9 hardware decode (incl. Safari 4K) + HEVC encode |
| **Internal Display** | 14" `2880×1800 @ 120Hz` OLED | ✅ `120/60 Hz` HiDPI, native `AppleBacklightDisplay` linear brightness + full wake restore (`dsyp`), 4-way rotation (`0°/90°/180°/270°` + portrait 2× HiDPI), DMC/DC6 (`4.0 W` idle) |
| **External Display** | Type-C DP Alt Mode | ✅ `60–200 Hz` native Retina icon HiDPI (`kMaxBProg=512`, verified `2560×1440@60–200Hz` / `1920×1080@75Hz`), cold/warm dock boot, hot-plug, dual-display DC9 sleep/wake |
| **Sleep & Wake** | Intel S0 Deep Idle | ✅ `S0i2.1 + DC9 + GFX0 D3hot`, `~1.0 W` sleep (`< 2%/h`), lid-close sleep, `221 ms` wake, single-press power-button sleep |
| **Sensors & Touch** | `BMI323` / `CM3218` / `GXTP7386` | ✅ Auto-rotation + native macOS Auto-Brightness (`v5` tunable `als_min_lux=2` floor prevents blackout); 10-point touch + 4096-level stylus (iPad 1-finger scroll + 2–5 finger gestures); [`MegaBookSensors.app`](kexts-and-tools/tools/MegaBookSensors.app) |
| **Audio** | Intel LNL + Realtek ALC897 | ✅ Quad speakers + internal mic (Layout `26` factory APO EQ + anti-pop EAPD boot/sleep/wake sequencing) |
| **Keyboard / Trackpad** | Magnetic USB Keyboard (`0x1c4f:0x0086`) | ✅ `VoodooUSBPTP v2.0.0` 4-finger gestures + top-row media keys + side volume keys (direct `IOUSBHostInterface` attach) |
| **Wi-Fi & Bluetooth** | Intel Wi-Fi 7 BE200 | ✅ Native macOS Wi-Fi menu (5GHz 867 Mbps) + Bluetooth `2.4.0` working |
| **USB & Battery** | LNL XHCI / Smart Battery | ✅ USB/docking, Android USB tethering, battery percentage & charging status working |

### 3. Pending Items & Limitations

1. **Deeper `S0i2.2` Idle**: Gated by native `AppleIntelICLUSBXHCI` and missing LNL Thunderbolt 4 / USB4 (`TDM0`) support; `S0i2.1 + DC9` (`~1.0 W`) is finalized for daily use.
2. **Validation & Key Mapping**: Final reboot stability check for `VoodooUSBPTP v2.0.0`, long-soak sleep check for `IntelXeFB-rotate v8`, and extra top-row key mappings (`F1`/`F11`/`F12`/lightning).
3. **Continuity**: AirDrop / AWDL is not supported by `AirportItlwm`.

### 4. Quick Start

1. **Configure SMBIOS & Boot**: Copy [`EFI/`](EFI/) to a USB/ESP partition and populate your own `MacBookPro16,2` `SystemSerialNumber`, `MLB`, `SystemUUID`, and `ROM` in [`EFI/OC/config.plist`](EFI/OC/config.plist) using GenSMBIOS.
2. **Install Graphics & Display Stack**: Fetch/build the `139 MB` `libLLVM.dylib` and pack `payload.tar` per [`kexts-and-tools/README.md`](kexts-and-tools/README.md), then run inside macOS:
   ```bash
   sudo sh scripts/arc130v/install_lnl_ui.sh
   sudo sh scripts/arc130v/one-key-hidpi.sh --on
   ```
   For rotation, portrait 2× HiDPI, sensors, and touchscreen controls, see [`scripts/sensors/`](scripts/sensors/) and [`docs/sensors/PROGRESS-sensors-and-rotation.md`](docs/sensors/PROGRESS-sensors-and-rotation.md).
3. **Restore Onboard Audio**: Install [`kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg`](kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg) and reboot.
4. **Verify**: Keep core `boot-args` (`tlbto_us=0`, `-xcpm_ipi`, `-intelxe_allow_lnl`, `-intelxefb_pipeb nmxheads=1`) intact; optionally run `sh scripts/arc130v/test_ui_accel.sh`, `sh scripts/arc130v/test_lnl_media.sh`, and `sh scripts/test_hybridpm.sh`.

### 5. Source Repos, Docs & Acknowledgements

- **Upstream & Subprojects**: [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) (fork: [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)) · [`universal-macos-hidpi`](https://github.com/yuanshuai2017/universal-macos-hidpi) · [`LnlI2CSensors-macOS`](https://github.com/yuanshuai2017/LnlI2CSensors-macOS) · [`VoodooUSBPTP`](https://github.com/yuanshuai2017/VoodooUSBPTP) · [`AppleALC`](https://github.com/yuanshuai2017/AppleALC) · [`Eric-AirportItlwm`](https://github.com/Ersiter/Eric-AirportItlwm) · [Acidanthera](https://github.com/acidanthera) · `S0ixStandby` · `SimpleHDA`
- **Repository Layout**: [`EFI/`](EFI/) · [`kexts-and-tools/`](kexts-and-tools/) · [`scripts/`](scripts/) · [`docs/`](docs/)
