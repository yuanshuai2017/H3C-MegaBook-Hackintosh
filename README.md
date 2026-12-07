# H3C MegaBook 14 Hackintosh (Intel Core Ultra 5 228V / Arc 130V Lunar Lake)

**[中文](#中文) | [English](#english)**

---

<a id="中文"></a>

## 中文

> **macOS 26.7.3 Tahoe (`Darwin 25.6.0`)** on **H3C MegaBook 14 (`SU V2.0`, Insyde BIOS `V500R001B01D019`, Lunar Lake Xe2_LPG)** — 含自研/适配的 **Intel Arc 130V (`8086:64a0`) Metal 3 + Media GT 硬件编解码驱动**、**Xe2_LPD 2.8K 120Hz OLED 显示与 `x^2.2` 背光驱动**、**Lunar Lake (`0xBD`) HybridPM 大小核调频插件**、**ALC897 四扬声器原厂 APO EQ 音频定制**、**`VoodooUSBPTP` 磁吸键盘/多指触控板一体化驱动** 与 **Intel BE200 Wi-Fi 7 / 蓝牙驱动配置**。

⚠️ **重要声明**：
- 本仓库中的 [`EFI/OC/config.plist`](EFI/OC/config.plist) 已脱敏 `MLB` / `ROM` / `SystemSerialNumber` / `SystemUUID`，**使用前请务必用 GenSMBIOS 重新生成你自己的三码（`MacBookPro16,2`）**。
- Lunar Lake 核显驱动仍在持续演进中，建议先放到 **U 盘 EFI** 测试，不要直接覆盖原有可启动 EFI。

### 1. 硬件配置与当前状态

| 部件 | 规格 | 当前状态 |
|---|---|---|
| **机型与引导** | H3C MegaBook 14（`SU V2.0`，Insyde BIOS `V500R001B01D019`） | ✅ OpenCore 正常启动 macOS 26.7.3 Tahoe |
| **CPU** | Intel Core Ultra 5 228V（Lunar Lake `0xBD`，4P Lion Cove + 4 LP-E Skymont） | ✅ 自适配 `HybridPM.kext` v0.1.7（解除 XCPM 锁频，P 核峰值 4.03 GHz，支持 RAPL/PL4 诊断） |
| **核显 (Primary GT)** | Intel Arc 130V（`8086:64a0`，Xe2_LPG `20.04`） | ✅ `IntelXe.kext` v0.1.7 + `NVMTLDriver` + `libnvmtl_translate.dylib`（GuC `70.72.1` + 共享/私有 Flat-CCS + WebGL2 `PCFShadowMap` 修复 + **默认开启 `GFX0` PCI D3hot + `XE2_GLOBAL_INVAL`**）；Edge MotionMark 1.3.1 **`1335.81 @ 90fps`**，零 `CAT/fault/ban/TDR/EBUSY` |
| **视频硬解/硬编 (Media GT)** | Xe2_LPM `20.00 rev 4`（VCS0 + HuC `9.4.13` + GSC `cv104.1.0`） | ✅ H.264 / HEVC / AV1 / VP9 全格式 VideoToolbox 硬解（含 Safari SSV 4K 零拷贝硬解）+ HEVC VBR 硬编（实测 **`108.8 fps`**，1200 MHz 满频解锁）+ `VCS0 PG (0x1a)`；纯 CLI `ffmpeg` 需预加载 `libmtl_preload.dylib` |
| **内建屏幕、背光与省电** | 14" EDO OLED `EE00QBA62.A`（`2880×1800 @ 120/60 Hz` eDP DSC，`10..507 nits`） | ✅ `IntelXeFB.kext` v0.1.7：2.8K HiDPI、120/60 Hz LRR、硬件光标、10-bit Gamma、`x^2.2` 感知背光、**DMC v2.29 + DC6 + 亮屏默认 `psr=0` 根治闪花 + Phase 4 Display 20.00 DC9/C10 PHY/DSC 1.2/PPS0 睡眠与 OUI 背光恢复**（静屏整机 **`4.0 W`**，7 次 DC9+D3hot 休眠唤醒 `0.50–0.67 s` 零错） |
| **内存** | 32 GB LPDDR5X-8533（统一内存，16 GB 显存共享） | ✅ 正常 |
| **电池与电源** | `VirtualSMC` + `SMCBatteryManager` + `ECEnabler` | ✅ 电量/充放电状态正常 |
| **板载音频** | Intel Lunar Lake-M (`8086:a828`) + Realtek ALC897（四扬声器 `0x14+0x15` + 内置麦 `0x12`，无 3.5mm 口） | ✅ 定制 `AppleALC.kext` v1.9.9（Layout `26` 内置原厂 10 段 APO EQ + `IdleTimeout=0` / Layout `25` 平直）+ `SimpleHDA.kext` v1.0.2 + `alctcsel=1`（见 [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)） |
| **磁吸键盘与触控板** | USB HID 磁吸键盘（`0x1c4f:0x0086`） | ✅ 自研一体化 `VoodooUSBPTP.kext` v1.1.0 + 补丁版 `VoodooInput.kext` v1.1.6：原生 4 指多指手势、顶排功能键透传、根治 `IOHIDDevice` 关机 Panic（见 [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md)） |
| **Wi-Fi** | Intel Wi-Fi 7 BE200（`8086:272B`） | ✅ `AirportItlwm-Tahoe-BE200.kext`（`FIX41` + 多 SSID/隐藏扫描补丁 + **RSN IE OUI C++ 悬空 UB 修复补丁**，已提交上游 PR [`Eric-AirportItlwm#11`](https://github.com/Ersiter/Eric-AirportItlwm/pull/11)），原生菜单、5GHz 80MHz 867 Mbps、国家码 `CN`（AirDrop/AWDL 暂关闭） |
| **蓝牙** | Intel BE200 USB（`8087:0036` @ `HS06`） | ✅ `IntelBluetoothFirmware` v2.4.0 + `IntelBTPatcher` v2.4.0 + `BlueToolFixup` v2.7.5（固件 `v17222 c17222` 正常开启） |
| **USB / 拓展坞** | `USBToolBox` + `UTBMap` + `XHCI-LNL.kext` + `HoRNDIS.kext` | ✅ 正常（含 LNL XHCI `8086:A87D` 绑定与 Android USB 共享） |
| **睡眠唤醒 (S0 Deep Idle)** | Intel S0ix (`PNP0D80` / `IOPMDeepIdleSupported`) | ✅ `S0ixStandby.kext v0.6.22` + `SSDT-DEEPIDLE` + `SSDT-PWRB-PRW0` + `Cpuid1Data=0x706E5` + **`IntelXe` D3hot + `IntelXeFB` DC9**：已打通 `CC7 99%` / `PC10 99%` / `SLP_S0 99.6%` (`S0i2.1 99.5%`)，11.2 分钟纯电池合盖零早醒（`~1.6–1.8 W`），GPU/Display 侧 14 组 PMC 位全部清零；平台侧 `_LID`/TCSS/USB2 解锁 `S0i2.2` 推进中 |
| **外接显示** | Type-C DP / HDMI | 🚧 Xe2_LPD C20 PHY + PICA/FIA 完整 modeset 待攻关（内部 eDP C10 PHY + DSC 1.2 已完成） |

### 2. 驱动开发项目与文档索引

| 开发线 | 独立源码仓 / 分支 | 总仓专题文档与补丁 |
|---|---|---|
| **Arc 130V 核显 & HybridPM** | [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)（`lnl-130v` @ `4175003` / `pr/lunar-lake` @ `e4c5406`） | [`docs/arc130v/STATUS.md`](docs/arc130v/STATUS.md) · [`PLAN.md`](docs/arc130v/PLAN.md) · [`DRIVER_DEV_LOG.md`](docs/DRIVER_DEV_LOG.md) · [`REPORT-lnl-gpu-freq-and-throttle.md`](docs/arc130v/REPORT-lnl-gpu-freq-and-throttle.md) · [`HANDOFF-lnl-macos-next.md`](docs/arc130v/HANDOFF-lnl-macos-next.md) |
| **S0 Deep Idle 睡眠唤醒** | `labrouss/S0ixStandby` (`v0.6.22`) + 自研 ACPI SSDT | [`docs/sleep/STATUS.md`](docs/sleep/STATUS.md) · [`docs/sleep/acpi/`](docs/sleep/acpi/) · [`scripts/sleep/`](scripts/sleep/) |
| **板载音频 (ALC897 + LNL)** | [`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC)（`h3c-megabook14-lnl` @ `82fcf4e`） | [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md) · [`docs/audio/`](docs/audio/) |
| **磁吸键盘与触控板** | [`yuanshuai2017/VoodooUSBPTP`](https://github.com/yuanshuai2017/VoodooUSBPTP)（`v1.1.0` @ `867cbfc`） | [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md) · [`docs/patches/voodooinput-terminate.patch`](docs/patches/voodooinput-terminate.patch) |
| **BE200 Wi-Fi 7 & 蓝牙** | `Ersiter/Eric-AirportItlwm` (`FIX41` + [PR #11](https://github.com/Ersiter/Eric-AirportItlwm/pull/11)) + `Eric-BlueToolFixup` (`v2.7.5`) | [`docs/be200/STATUS.md`](docs/be200/STATUS.md) · [`0001-wcl-iwx-multi-ssid-hidden-scan.patch`](docs/patches/0001-wcl-iwx-multi-ssid-hidden-scan.patch) · [`0002-net80211-fix-oui-cpp-lifetime-ub.patch`](docs/patches/0002-net80211-fix-oui-cpp-lifetime-ub.patch) |

#### 核心里程碑摘要（Arc 130V `8086:64a0` @ `4175003`）
- **Primary GT 20.04 + 共享/私有 Flat-CCS + WebGL2 修复**：GuC `70.72.1` + `surfvram=2` + `sys_flat_ccs=2` + 跨进程共享 Tile4 + Flat-CCS（`4_TILED_LNL_CCS`）+ 沙盒安全私有 Flat-CCS 查询（`QUERY_IGPU_CCS`）+ `svpark`；无需重编 Mesa，全桌面 100% 命中 `T4C`；`metal2vulkan` 修复 WebGL2 Three.js `PCFShadowMap` 白屏；`nvmtl_isync_list` + `nvmtl_fo_partition` + `nvmtl_privpark` 优化多窗口闪屏与启动台/Dock 动画；Edge MotionMark 1.3.1 **`1335.81 @ 90fps`**，零 `CAT/fault/ban/TDR/EBUSY`。
- **S0 Deep Idle 整机休眠唤醒（Phase 4 DC9 + `GFX0` PCI D3hot）**：配合 `S0ixStandby.kext v0.6.22` + `SSDT-DEEPIDLE` + `SSDT-PWRB-PRW0` + `Cpuid1Data = 0x706E5`，`IntelXe` 默认开启 `GFX0` PCI D3hot 与休眠前 `XE2_GLOBAL_INVAL`，`IntelXeFB` 完成 Display 20.00 DC9（完整下电/恢复 Pipe A、2-engine DSC 1.2、C10 PHY、eDP `PPS0`、CDCLK/DBUF/PICA）与唤醒重写 Intel OUI `{0x00, 0xAA, 0x01}` 恢复 OLED 亮度；实测连续 7 次 DC9 + D3hot 休眠唤醒全通过（`WakeTime 0.50–0.67 s`，`GT0 RC6 100%`，`Media MC6 100%`，GPU/Display 侧 14 组 PMC 位全部清零变 `1`）。
- **Media GT 20.00 + Safari SSV 硬解**：VCS0 + HuC `9.4.13` + GSC `cv104.1.0` 冷启自加载，GSCCS0 + PXP 4.3 认证通过，1200 MHz 满频解锁；H.264/HEVC/AV1/VP9 硬解全支持，HEVC VBR 硬编+硬解实测 **`108.8 fps`**；通过 `nvmtl_companion()` 与一键脚本 `install-safari-ssv.sh` 打通 Safari `WebKit.GPU` 4K H.264 零拷贝硬解（1147 帧 / 0 CPU copy / 0 errors）。
- **Xe2_LPD OLED 显示、背光与整机省电**：`2880×1800 @ 120/60 Hz` HiDPI、硬件光标、10-bit Gamma、`x^2.2` 感知背光曲线；开机加载 **DMC v2.29**、关闭冗余 `PW_2/PW_B/PW_C`、开启 **DC6 + 空闲 VBLANK 屏蔽 + VCS0 PG (0x1a)**，亮屏默认 `bootPsr=0` 根治下半屏偶发闪花，实测静屏整机功耗从 **`8.9–11.7 W` 降至 `4.0 W`**。
- **GitHub Actions CI**：锁定 `linux-firmware 20261019` 自动拉取 LNL GuC/HuC/GSC 固件并跑通全套 9 组宿主机单测与 `devices.py`，自动打包 `EFI-Kexts.zip`、`macOS-Runtime.zip`（含 `safari-ssv/`）及 `SHA256SUMS.txt`。

### 3. 仓库目录结构

```text
H3C-MegaBook-Hackintosh/
├── EFI/                      # 实机验证可启动 OpenCore EFI（SMBIOS 已脱敏）
├── kexts-and-tools/          # /Library/Extensions 与 /Library/GPUBundles 套件、无线蓝牙归档、HAL 安装包与诊断工具
├── scripts/                  # macOS 安装、诊断与日志采集脚本（含 scripts/arc130v/ 完整构建/安装/验收套件）
└── docs/                     # 各硬件线专题文档、路线图、性能报告、交接文档与源码补丁
```

> **关于 `libLLVM.dylib`（139 MB）**：`NVMTLDriverLib.bundle` 完整运行依赖约 139 MB 的 `air-runtime/libLLVM.dylib`，因超过 GitHub 单文件 100 MB 限制未提交至 Git 仓库，请从 [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)（`lnl-130v` 分支）编译获取或使用 GitHub Releases 分发的 `payload.tar`。详情见 [`kexts-and-tools/README.md`](kexts-and-tools/README.md)。

### 4. 关键引导参数与安装步骤

当前实机验证的 `boot-args`：
```text
-v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -s0ixdbg -xcpm_ipi -s0ixpcidump -s0ixwifipm -s0ixpmcdump
```
- `idlehalt=0 tlbto_us=0`：Lunar Lake（`X86_BUG_MONITOR`）防开机卡死必需。
- `intelxe_surfvram=2 intelxe_sys_flat_ccs=2`：开启 Arc 130V `surfvram` 共享与系统内存 Flat-CCS 支持。
- `itlwm_cc=CN`：Intel BE200 请求中国区监管域，尽早解锁 5GHz 主动扫描信道。
- `-s0ixd3 -s0ixwifipm -xcpm_ipi`：启用 `S0ixStandby` 将无驱动 PCI 设备与 BE200 Wi-Fi 置入 D3hot/L1.2 并开启 XCPM IPI 唤醒；`-s0ixdbg -s0ixpcidump -s0ixpmcdump` 为 S0ix/PMC 调试参数（日常稳定态可省略）。
- 关键 Quirks：`SecureBootModel = Disabled`、`csr-active-config = 03080000`、`DisableIoMapper = true`、`DisableLinkeditJettison = true`、`ProvideCurrentCpuInfo = true`、`LapicKernelPanic = true`、`PowerTimeoutKernelPanic = true`、`WhateverGreen.kext = Disabled`。

#### 安装图形栈与音频 HAL（macOS 端）
1. 用本仓库 `EFI/`（用 GenSMBIOS 填入你自己的 `MacBookPro16,2` 三码后）放入 U 盘/ESP 启动进 macOS；
2. 补齐 `libLLVM.dylib` 并打包 `payload.tar` 后，执行图形栈安装与 HiDPI 配置：
   ```bash
   sudo sh scripts/arc130v/install_lnl_ui.sh
   sudo sh scripts/arc130v/hidpi_lnl.sh --install
   ```
3. 如需恢复 Tahoe 板载音频 CoreAudio HAL，运行安装 [`kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg`](kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg)；
4. 重启后可执行验收与诊断脚本：
   ```bash
   sh scripts/arc130v/test_ui_accel.sh
   sh scripts/arc130v/test_lnl_media.sh
   sh scripts/test_hybridpm.sh
   ```

### 5. 已知限制与后续计划

1. **S0 Deep Idle 平台侧 `S0i2.2` 排查**：GPU/Display 侧 14 组 LNL PMC 位已 100% 清零（DC9 + D3hot）；下一步修复 ACPI `_LID -> ECRD` 报错与平台侧 `TCSS/FIA/PCIe/USB2` 位解锁 `S0i2.2`（目标 `< 0.8 W`）。
2. **中长期硬件完善**：Type-C 外接显示（Xe2_LPD C10/C20 PHY + PICA/FIA 完整 modeset）、本体汇顶 I2C 触摸屏（`GXTP738`）与部分顶排特殊键映射（`F1`/`F11`/`F12`/闪电键）。

### 6. 致谢

- [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) — Intel Xe2 macOS 驱动与 HybridPM 上游项目
- [`Ersiter/Eric-AirportItlwm`](https://github.com/Ersiter/Eric-AirportItlwm) & [`OpenIntelWireless`](https://github.com/OpenIntelWireless) — Intel BE200 Wi-Fi 7 与蓝牙驱动
- [Acidanthera](https://github.com/acidanthera) — OpenCore、Lilu、VirtualSMC、AppleALC、VoodooInput、MacKernelSDK
- [SimpleHDA](https://github.com) & [Mesa ANV](https://mesa3d.org/) & Linux `drm/xe` — Tahoe HDA 恢复与 Xe2 硬件参考

---

<a id="english"></a>

## English

> **macOS 26.7.3 Tahoe (`Darwin 25.6.0`)** on **H3C MegaBook 14 (`SU V2.0`, Insyde BIOS `V500R001B01D019`, Lunar Lake Xe2_LPG)** — featuring custom/adapted **Intel Arc 130V (`8086:64a0`) Metal 3 + Media GT hardware encode/decode drivers**, **Xe2_LPD 2.8K 120Hz OLED display & `x^2.2` backlight driver**, **Lunar Lake (`0xBD`) HybridPM hybrid-core power management**, **ALC897 quad-speaker factory APO EQ audio tuning**, **unified `VoodooUSBPTP` magnetic keyboard/multitouch trackpad driver**, and **Intel BE200 Wi-Fi 7 / Bluetooth configuration**.

⚠️ **Important Notes**:
- [`EFI/OC/config.plist`](EFI/OC/config.plist) in this repository has sanitized `MLB`, `ROM`, `SystemSerialNumber`, and `SystemUUID` placeholders. **You must generate your own SMBIOS (`MacBookPro16,2`) with GenSMBIOS before booting.**
- The Lunar Lake iGPU driver stack is under active development; test on a **USB drive EFI** first instead of overwriting your working EFI directly.

### 1. Hardware & Current Status

| Component | Specification | Status |
|---|---|---|
| **Model & Bootloader** | H3C MegaBook 14 (`SU V2.0`, Insyde BIOS `V500R001B01D019`) | ✅ Boots macOS 26.7.3 Tahoe cleanly via OpenCore |
| **CPU** | Intel Core Ultra 5 228V (Lunar Lake `0xBD`, 4P Lion Cove + 4 LP-E Skymont) | ✅ Adapted `HybridPM.kext` v0.1.7 (unlocks XCPM frequency cap, 4.03 GHz P-core peak, RAPL/PL4 diagnostics) |
| **iGPU (Primary GT)** | Intel Arc 130V (`8086:64a0`, Xe2_LPG `20.04`) | ✅ `IntelXe.kext` v0.1.7 + `NVMTLDriver` + `libnvmtl_translate.dylib` (GuC `70.72.1` + shared/private Flat-CCS + WebGL2 `PCFShadowMap` fix + **default `GFX0` PCI D3hot + `XE2_GLOBAL_INVAL`**); Edge MotionMark 1.3.1 **`1335.81 @ 90fps`**, zero `CAT/fault/ban/TDR/EBUSY` |
| **Media Engine (Media GT)** | Xe2_LPM `20.00 rev 4` (VCS0 + HuC `9.4.13` + GSC `cv104.1.0`) | ✅ H.264 / HEVC / AV1 / VP9 VideoToolbox hardware decode (incl. Safari SSV 4K zero-copy decode) + HEVC VBR hardware encode (**`108.8 fps`** measured, 1200 MHz unlocked) + `VCS0 PG (0x1a)`; pure CLI `ffmpeg` requires preloading `libmtl_preload.dylib` |
| **Internal Display, Backlight & Power** | 14" EDO OLED `EE00QBA62.A` (`2880×1800 @ 120/60 Hz` eDP DSC, `10..507 nits`) | ✅ `IntelXeFB.kext` v0.1.7: 2.8K HiDPI, 120/60 Hz LRR, hardware cursor, 10-bit Gamma, `x^2.2` perceptual backlight, **DMC v2.29 + DC6 + default `psr=0` flicker fix + Phase 4 Display 20.00 DC9/C10 PHY/DSC 1.2/PPS0 sleep & OUI backlight restore** (**`4.0 W`** idle, 7/7 DC9+D3hot wakes `0.50–0.67 s`) |
| **Memory** | 32 GB LPDDR5X-8533 (Unified Memory, 16 GB shared VRAM) | ✅ Working |
| **Battery & Power** | `VirtualSMC` + `SMCBatteryManager` + `ECEnabler` | ✅ Battery percentage & charge status working |
| **Onboard Audio** | Intel Lunar Lake-M (`8086:a828`) + Realtek ALC897 (Quad Speakers `0x14+0x15` + Internal Mic `0x12`, no 3.5mm jack) | ✅ Custom `AppleALC.kext` v1.9.9 (Layout `26` with factory 10-band APO EQ + `IdleTimeout=0` / Layout `25` flat) + `SimpleHDA.kext` v1.0.2 + `alctcsel=1` (see [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)) |
| **Magnetic Keyboard & Trackpad** | USB HID Magnetic Keyboard (`0x1c4f:0x0086`) | ✅ Custom unified `VoodooUSBPTP.kext` v1.1.0 + patched `VoodooInput.kext` v1.1.6: native 4-finger PTP gestures, top-row media/brightness keys, `IOHIDDevice` shutdown panic fix (see [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md)) |
| **Wi-Fi** | Intel Wi-Fi 7 BE200 (`8086:272B`) | ✅ `AirportItlwm-Tahoe-BE200.kext` (`FIX41` + multi-SSID/hidden scan patch + **RSN IE OUI C++ UB fix**, upstream PR [`Eric-AirportItlwm#11`](https://github.com/Ersiter/Eric-AirportItlwm/pull/11)), native macOS menu, 5GHz 80MHz 867 Mbps, domain `CN` (AirDrop/AWDL disabled) |
| **Bluetooth** | Intel BE200 USB (`8087:0036` @ `HS06`) | ✅ `IntelBluetoothFirmware` v2.4.0 + `IntelBTPatcher` v2.4.0 + `BlueToolFixup` v2.7.5 (firmware `v17222 c17222` loaded & active) |
| **USB / Docking** | `USBToolBox` + `UTBMap` + `XHCI-LNL.kext` + `HoRNDIS.kext` | ✅ Working (includes LNL XHCI `8086:A87D` binding & Android USB tethering) |
| **System Sleep (S0 Deep Idle)** | Intel S0ix (`PNP0D80` / `IOPMDeepIdleSupported`) | ✅ `S0ixStandby.kext v0.6.22` + `SSDT-DEEPIDLE` + `SSDT-PWRB-PRW0` + `Cpuid1Data=0x706E5` + **`IntelXe` D3hot + `IntelXeFB` DC9**: `CC7 99%` / `PC10 99%` / `SLP_S0 99.6%` (`S0i2.1 99.5%`), 11.2 min lid-close (`~1.6–1.8 W`), all 14 GPU/Display PMC bits cleared; platform `_LID`/TCSS/USB2 tuning for `S0i2.2` ongoing |
| **External Display** | Type-C DP / HDMI | 🚧 Xe2_LPD C20 PHY + PICA/FIA full modeset WIP (internal eDP C10 PHY + DSC 1.2 complete) |

### 2. Driver Repositories & Documentation Index

| Track | Source Repo / Branch | Docs & Patches in This Repo |
|---|---|---|
| **Arc 130V GPU & HybridPM** | [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver) (`lnl-130v` @ `4175003` / `pr/lunar-lake` @ `e4c5406`) | [`docs/arc130v/STATUS.md`](docs/arc130v/STATUS.md) · [`PLAN.md`](docs/arc130v/PLAN.md) · [`DRIVER_DEV_LOG.md`](docs/DRIVER_DEV_LOG.md) · [`REPORT-lnl-gpu-freq-and-throttle.md`](docs/arc130v/REPORT-lnl-gpu-freq-and-throttle.md) · [`HANDOFF-lnl-macos-next.md`](docs/arc130v/HANDOFF-lnl-macos-next.md) |
| **S0 Deep Idle Sleep** | `labrouss/S0ixStandby` (`v0.6.22`) + custom ACPI SSDTs | [`docs/sleep/STATUS.md`](docs/sleep/STATUS.md) · [`docs/sleep/acpi/`](docs/sleep/acpi/) · [`scripts/sleep/`](scripts/sleep/) |
| **Onboard Audio (ALC897 + LNL)** | [`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC) (`h3c-megabook14-lnl` @ `82fcf4e`) | [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md) · [`docs/audio/`](docs/audio/) |
| **Keyboard & Trackpad** | [`yuanshuai2017/VoodooUSBPTP`](https://github.com/yuanshuai2017/VoodooUSBPTP) (`v1.1.0` @ `867cbfc`) | [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md) · [`docs/patches/voodooinput-terminate.patch`](docs/patches/voodooinput-terminate.patch) |
| **BE200 Wi-Fi 7 & Bluetooth** | `Ersiter/Eric-AirportItlwm` (`FIX41` + [PR #11](https://github.com/Ersiter/Eric-AirportItlwm/pull/11)) + `Eric-BlueToolFixup` (`v2.7.5`) | [`docs/be200/STATUS.md`](docs/be200/STATUS.md) · [`0001-wcl-iwx-multi-ssid-hidden-scan.patch`](docs/patches/0001-wcl-iwx-multi-ssid-hidden-scan.patch) · [`0002-net80211-fix-oui-cpp-lifetime-ub.patch`](docs/patches/0002-net80211-fix-oui-cpp-lifetime-ub.patch) |

#### Key Milestones (Arc 130V `8086:64a0` @ `4175003`)
- **Primary GT 20.04, Shared/Private Flat-CCS & WebGL2 Fix**: GuC `70.72.1` + `surfvram=2` + `sys_flat_ccs=2` + cross-process shared Tile4 + Flat-CCS (`4_TILED_LNL_CCS`) + sandbox-safe private Flat-CCS query (`QUERY_IGPU_CCS`) + `svpark`; no Mesa rebuild needed, 100% desktop `T4C` coverage; `metal2vulkan` fixes WebGL2 Three.js `PCFShadowMap` white screens; `nvmtl_isync_list` + `nvmtl_fo_partition` + `nvmtl_privpark` fix window-switch flicker and optimize Launchpad/Dock animations; Edge MotionMark 1.3.1 scores **`1335.81 @ 90fps`** with zero `CAT/fault/ban/TDR/EBUSY`.
- **S0 Deep Idle System Sleep & Wake (Phase 4 DC9 + `GFX0` PCI D3hot)**: Combined with `S0ixStandby.kext v0.6.22` + `SSDT-DEEPIDLE` + `SSDT-PWRB-PRW0` + `Cpuid1Data = 0x706E5`, `IntelXe` enables `GFX0` PCI D3hot + pre-sleep `XE2_GLOBAL_INVAL`, while `IntelXeFB` performs full Display 20.00 DC9 power-down/restore (Pipe A, 2-engine DSC 1.2, C10 PHY, eDP `PPS0`, CDCLK/DBUF/PICA) and rewrites Intel Source OUI `{0x00, 0xAA, 0x01}` on wake for OLED brightness; passes 7/7 DC9 + D3hot cycles (**`0.50–0.67 s`** wake, `GT0 RC6 100%`, `Media MC6 100%`, all 14 GPU/Display PMC bits cleared to `1`).
- **Media GT 20.00 & Safari SSV Decode**: Cold-boot auto-load of VCS0 + HuC `9.4.13` + GSC `cv104.1.0`, GSCCS0 + PXP 4.3 authentication, and 1200 MHz unlocked; full H.264/HEVC/AV1/VP9 hardware decode and **`108.8 fps`** HEVC VBR transcode; `nvmtl_companion()` + one-command `install-safari-ssv.sh` enables zero-copy 4K H.264 hardware decode in Safari `WebKit.GPU` (1147 frames / 0 CPU copies / 0 errors).
- **Xe2_LPD OLED Display, Backlight & Power Saving**: `2880×1800 @ 120/60 Hz` HiDPI, hardware cursor, 10-bit Gamma, pure-integer 65-point `x^2.2` perceptual backlight curve; **DMC v2.29** boot loading, unused `PW_2/PW_B/PW_C` disabled, **DC6 + idle VBLANK masking + VCS0 PG (0x1a)** enabled by default, and awake `bootPsr=0` eliminating bottom-half screen flicker, cutting static screen power from **`8.9–11.7 W` down to `4.0 W`**.
- **GitHub Actions CI**: Pinned `linux-firmware 20261019` fetching LNL GuC/HuC/GSC firmware, passing all 9 host unit-test suites and `devices.py`, and packaging `EFI-Kexts.zip`, `macOS-Runtime.zip` (incl. `safari-ssv/`), and `SHA256SUMS.txt`.

### 3. Repository Structure

```text
H3C-MegaBook-Hackintosh/
├── EFI/                      # Verified bootable OpenCore EFI (sanitized SMBIOS)
├── kexts-and-tools/          # /Library/Extensions & /Library/GPUBundles payloads, Wi-Fi/BT archives, HAL pkg & diagnostic tools
├── scripts/                  # macOS installation, diagnostics & log collection scripts (incl. scripts/arc130v/)
└── docs/                     # Per-subsystem technical docs, roadmaps, performance reports, handoffs & source patches
```

> **About `libLLVM.dylib` (139 MB)**: The full `NVMTLDriverLib.bundle` runtime requires `air-runtime/libLLVM.dylib` (~139 MB), which exceeds GitHub's 100 MB single-file limit and is therefore omitted from Git. Build or fetch it from [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver) (`lnl-130v` branch), or download `payload.tar` from GitHub Releases. See [`kexts-and-tools/README.md`](kexts-and-tools/README.md) for details.

### 4. Key Boot Arguments & Installation

Verified `boot-args`:
```text
-v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -s0ixdbg -xcpm_ipi -s0ixpcidump -s0ixwifipm -s0ixpmcdump
```
- `idlehalt=0 tlbto_us=0`: Required on Lunar Lake (`X86_BUG_MONITOR`) to prevent boot hangs.
- `intelxe_surfvram=2 intelxe_sys_flat_ccs=2`: Enables Arc 130V `surfvram` surface sharing and system-memory Flat-CCS.
- `itlwm_cc=CN`: Requests the `CN` regulatory domain early for Intel BE200 5GHz active scanning.
- `-s0ixd3 -s0ixwifipm -xcpm_ipi`: Enables `S0ixStandby` D3hot/L1.2 for driverless PCI devices + BE200 Wi-Fi and XCPM IPI wake; `-s0ixdbg -s0ixpcidump -s0ixpmcdump` are S0ix/PMC debug flags (optional for daily use).
- Key Quirks: `SecureBootModel = Disabled`, `csr-active-config = 03080000`, `DisableIoMapper = true`, `DisableLinkeditJettison = true`, `ProvideCurrentCpuInfo = true`, `LapicKernelPanic = true`, `PowerTimeoutKernelPanic = true`, `WhateverGreen.kext = Disabled`.

#### Installing Graphics Stack & Audio HAL (macOS)
1. Populate your own `MacBookPro16,2` SMBIOS into `EFI/OC/config.plist` using GenSMBIOS and boot macOS from USB/ESP;
2. Add `libLLVM.dylib` and package `payload.tar`, then install the graphics stack and HiDPI overrides:
   ```bash
   sudo sh scripts/arc130v/install_lnl_ui.sh
   sudo sh scripts/arc130v/hidpi_lnl.sh --install
   ```
3. Install [`kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg`](kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg) to restore the CoreAudio HAL for onboard ALC897 audio on macOS 26 Tahoe;
4. After rebooting, run verification scripts:
   ```bash
   sh scripts/arc130v/test_ui_accel.sh
   sh scripts/arc130v/test_lnl_media.sh
   sh scripts/test_hybridpm.sh
   ```

### 5. Known Limitations & Roadmap

1. **Platform `S0i2.2` Sleep Tuning**: All 14 GPU/Display LNL PMC bits are cleared (DC9 + D3hot); next focus is fixing ACPI `_LID -> ECRD` and platform `TCSS/FIA/PCIe/USB2` bits to unlock `S0i2.2` (`< 0.8 W` target).
2. **Long-Term Hardware Items**: Type-C external display (Xe2_LPD C10/C20 PHY + PICA/FIA full modeset), onboard Goodix I2C touchscreen (`GXTP738`), and extra top-row key mappings (`F1`/`F11`/`F12`/lightning key).

### 6. Acknowledgements

- [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) — Upstream Intel Xe2 macOS driver & HybridPM
- [`Ersiter/Eric-AirportItlwm`](https://github.com/Ersiter/Eric-AirportItlwm) & [`OpenIntelWireless`](https://github.com/OpenIntelWireless) — Intel BE200 Wi-Fi 7 & Bluetooth drivers
- [Acidanthera](https://github.com/acidanthera) — OpenCore, Lilu, VirtualSMC, AppleALC, VoodooInput, MacKernelSDK
- [SimpleHDA](https://github.com) & [Mesa ANV](https://mesa3d.org/) & Linux `drm/xe` — Tahoe HDA restoration & Xe2 hardware references
