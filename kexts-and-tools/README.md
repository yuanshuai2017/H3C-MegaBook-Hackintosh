# Kexts & Diagnostic Tools (`kexts-and-tools/`)

本目录存放需要安装到 macOS `/Library/Extensions` 与 `/Library/GPUBundles` 的驱动/运行库、原始无线蓝牙归档包以及用户态诊断工具：

## 1. 已包含的文件

| 路径 | 来源 / 版本 | 说明 |
|---|---|---|
| `Library/Extensions/IntelXeFB.kext` | `lnl-130v-rotate-backlight @ d28bed6`（基于 `bafb99f`） | Xe2_LPD Display `20.00`：内建 eDP C10 PHY / DSC 1.2 / DC9 休眠唤醒 + Type-C DP Alt Mode 外接显示（`kMaxBProg=512`，支持 60–200Hz 高刷屏 5 格原生 Retina HiDPI）+ **Metal 合成四向旋转、原生 `AppleBacklightDisplay` / `linear-brightness` 与 `dsyp` 电源状态** |
| `Library/Extensions/NMXAccel.kext` | `lnl-130v-typec-display @ 1be858e` | Lunar Lake `8086:64a0` IOAccelerator 桥接、统一内存 16 GB 显存、双头 `surfvram_wsfull`（Pipe A + Pipe B）与硬件翻页 |
| `Library/Extensions/NMXAGDC.kext` | `lnl-130v` | AGDC 桥接与 Pipe Gamma |
| `Library/GPUBundles/NVMTLDriverLib.bundle` | `lnl-130v-typec-display @ 1be858e` | Metal 用户态插件、`NVMTLDriver`（动画优化/Safari `nvmtl_companion`/共享+私有 `Flat-CCS`/多屏 128 槽 `g_ws_surf` 同步修复）与 `libnvmtl_translate.dylib`（WebGL2 `PCFShadowMap` 修复；**已排除超过 100 MB 的 `libLLVM.dylib`**） |
| `Library/GPUBundles/nvmtl/` | `lnl-130v` | Mesa ANV Vulkan (`libvulkan_intel.dylib`, `intel_icd.json`) 及 VideoToolbox 硬解/硬编插件 (`libintelxeav1dec.dylib`, `libintelxevenc.dylib`, `libavcodec.63.dylib`, `libavutil.61.dylib`) |
| `OpenUSB4-src/` | [`yuanshuai2017/OpenUSB4`](https://github.com/yuanshuai2017/OpenUSB4) (`v0.8.0` @ `6938380`) | 自研 Intel 11 代～Panther Lake 雷电 4 / USB4 SW CM 内核驱动源码（原 `LNLUSB4`，合入 Arrow Lake-S 支持、`-fno-use-cxa-atexit` 与下游 `NOTIFY_ACK` 防风暴；含双口 40 Gbps PCIe 隧道、热插拔、§6.9 冷/热启免拔插、纯 MSI 低功耗、`TDM0 D3hot + _PS3` 与热拔出 `TRP0/1` LTR 清零 S0ix 闭环；编译产物已集成在 `EFI/OC/Kexts/OpenUSB4.kext`） |
| `SimpleHDA-HAL-1.0.2.pkg` | `SimpleHDA v1.0.2` | macOS 26 Tahoe CoreAudio HAL 音频恢复安装包 |
| `BlueToolFixup-2.7.5-Release.zip` | `Eric-BlueToolFixup v2.7.5` | BE200 / AirPods FastConnect 蓝牙协议栈修复归档 |
| `IntelBluetooth-v2.4.0.zip` | `OpenIntelWireless v2.4.0` | `IntelBluetoothFirmware` + `IntelBTPatcher` 原始归档 |
| `S0ixStandby-0.6.22-Release.zip` | `labrouss/S0ixStandby v0.6.22` | Lunar Lake S0 Deep Idle / Modern Standby (`PNP0D80`) 驱动归档（解压版已集成在 `EFI/OC/Kexts/`） |
| `Displays/DisplayVendorID-148f/DisplayProductID-1428` | `IntelXeFB-rotate v4` | 内建 2.8K OLED 横竖屏全套 2× Retina HiDPI @ 120 Hz 覆盖文件（装至 `/Library/Displays/Contents/Resources/Overrides/`） |
| `tools/MegaBookSensors.app` / `rotate_display(.c)` | `LnlI2CSensors-macOS @ cf60505` (`v5`/`v5.1`/`v8`) | 顶部菜单栏传感器与触控旋转控制 App（自动旋转 / 原生或 60Hz 自动亮度 / **`⌘T` 触摸屏开关** / **iPad 单指滚动与鼠标拖拽一键切换**）及旋转 CLI 与源码 |
| `tools/hpmstat` | `HybridPM v0.1.10` | `HybridPM` 实时功耗（W）、PL1/PL2、每核 GHz、HWP 与 `NPU0`/`OSE0` D3hot 查看器 |
| `tools/list_modes` | `lnl-130v` | CoreDisplay / WindowServer 全部分辨率与刷新率枚举工具 |
| `tools/mtl_props` / `mtl_smoke` / `mtl_cube_read` | `lnl-130v` | Metal 3 属性、计算着色器与渲染像素回读验证工具 |
| `tools/libmtl_preload.dylib` | `lnl-130v` | 可选：纯 CLI `ffmpeg` / VideoProc 预加载 Metal 用（`DYLD_INSERT_LIBRARIES`） |
| `tools/ptp_probe` / `ptp_probe.c` | `VoodooUSBPTP v2.0.0` | 用户态抓取 USB-PTP 多指与 Consumer HID 报文的诊断工具及源码 |

*(注：`IntelXe.kext`、`HybridPM.kext` v0.1.10、`LnlI2CSensors.kext` v5、`LnlI2CTouch.kext` v5.1、`OpenUSB4.kext` v0.8.0、`VoodooUSBPTP.kext` v2.0.0、`VoodooInput.kext`、`AppleALC.kext`（`bf1d168`）、`SimpleHDA.kext`、`AirportItlwm-Tahoe-BE200.kext` 与蓝牙 kext 已直接集成在根目录 `EFI/OC/Kexts/` 中。)*

## 2. 关于完整 `payload.tar` 与 `libLLVM.dylib`（> 100 MB）

`Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/air-runtime/libLLVM.dylib` 体积约 **139 MB**，超过 GitHub 单文件 100 MB 限制，因此未直接提交至 Git 仓库。如需补齐该文件或制作完整 `payload.tar`：
1. 从驱动仓库 [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver)（`lnl-130v` 分支）按上游说明编译/获取 `air-runtime/libLLVM.dylib`；
2. 将 `libLLVM.dylib` 放回 `NVMTLDriverLib.bundle/Contents/MacOS/air-runtime/libLLVM.dylib` 后重新 ad-hoc 签名并打包 `payload.tar`，配合 `scripts/arc130v/install_lnl_ui.sh`（或单独更新脚本 `install_svpark_nvmtl.sh` / `install_intelxefb.sh`）安装。
