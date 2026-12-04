# H3C MegaBook 14 板载音频驱动说明（Lunar Lake `8086:a828` + Realtek ALC897 / macOS 26 Tahoe）

## 1. 硬件拓扑（基于 Linux 原厂 Codec Dump 实测）

- **音频控制器**：Intel Lunar Lake-M HD Audio / ACE DSP（PCI `00:1f.3`，`PciRoot(0x0)/Pci(0x1F,0x3)`，`8086:a828`，Subsys `193d:5001`，出厂 PCI Class Code `040100`）
- **音频编解码器（Codec）**：Realtek **ALC897**（`0x10ec0897`，Rev `0x100402`，走标准 HD Audio 总线，非 SoundWire，无外置智能功放）
- **物理接口分布**（完整原厂 dump 见 [`audio/card0_codec_0.txt`](audio/card0_codec_0.txt) 与 [`audio/sysfs_hda_pins.txt`](audio/sysfs_hda_pins.txt)）：

| 功能 | Node ID | 原厂 Pin Default | 信号路径 | 备注 |
| :--- | :---: | :---: | :--- | :--- |
| **主扬声器** | `0x14` (20) | `0x90170110` | `0x14 ← 0x0c ← 0x02` | 含 `EAPD` 功放使能（`0x01470c02`），休眠唤醒自动重开 |
| **低音扬声器** | `0x15` (21) | `0x90170112` | `0x15 ← 0x0d ← 0x03` | 四扬声器（2+2）配置 |
| **内置麦克风** | `0x12` (18) | `0x90a60120` | `0x07 ← 0x12` | 直连 ALC897（非 Intel DMIC），原生可用 |
| 其余所有引脚 | `0x16`–`0x1f` | `0x411111f0` | 未连接 | 本机无 3.5mm 耳机孔 |

---

## 2. macOS 26 Tahoe 驱动架构与定制改动

1. **恢复原生 `AppleHDA` 堆栈与 HAL 插件（免破系统卷）**：
   - 使用 [`laobamac/SimpleHDA`](https://github.com/laobamac/SimpleHDA)（`SimpleHDA.kext` v1.0.2）配合 OpenCore `Kernel -> Quirks -> DisableLinkeditJettison = true`，在内存中动态恢复原版 `AppleHDA`，无需 OCLP Root Patch 或下载 KDK。
   - OpenCore `Kernel -> Add` 加载顺序必须严格满足：**`Lilu.kext` → `AppleALC.kext` → `SimpleHDA.kext`**（`MinKernel = 25.0.0`）。
   - **强烈建议安装 [`SimpleHDA-HAL-1.0.2.pkg`](../kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg)**（安装至 `/Library/Audio/Plug-Ins/SimpleHDA/AppleHDAHALPlugIn.bundle`）：可恢复原版 CoreAudio HAL 路径并消除通知/启流开头的爆音。
2. **定制版 `AppleALC.kext`（v1.9.9，源码补丁见 [`audio/`](audio/) 与 [`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC) `h3c-megabook14-lnl` 分支）**：
   - **`Controllers.plist` 原生加入 Intel Lunar Lake-M (`0xA828`)**：补丁 `AppleHDAController` 将硬件 Device ID 映射至 `0x9D70`，无需在 `DeviceProperties` 中仿冒 `device-id`。
   - **新增 `ALC897` Layout `25`（默认推荐，四扬声器 + 内置麦 + 零爆音）**：
     - 使用苹果原生 `SoftwareDSP`（`DspVolume` + `Dsp2To4Splitter` + `Dsp4ChOutput`），系统侧呈现为标准的 2 声道「内建扬声器」与「内建麦克风」，底层自动分发至 `0x02`（主扬声器 `Ch 1/2`）与 `0x03`（低音扬声器 `Ch 3/4`），全部 4 个扬声器同步发声且支持原生音量键控制；
     - 彻底移除不存在的 `0x1b` 3.5mm 耳机孔，避免悬空引脚误报耳机插入导致扬声器静音；
     - 内置 **`IdleTimeout = 0`**（对齐 Windows 原厂 `oem11.inf` `ConservationIdleTime=0 / PerformanceIdleTime=0` 策略），亮屏待机时跳过 30 秒空闲掉 `D3` 下电（避免唤醒爆音，0 后台进程、0 定时器开销），整机睡眠时仍正常调用 `setPowerStateToSleep()` 断电。
   - **新增 `ALC897` Layout `24`（备用，仅主扬声器 `0x14` + 内置麦 `0x12`）**：纯单 DAC 2 声道保底布局（同样含 `IdleTimeout = 0`）。

---

## 3. OpenCore `DeviceProperties` 关键配置

在 `DeviceProperties -> Add` 下为 `PciRoot(0x0)/Pci(0x1F,0x3)` 注入以下四项（均已预置在本仓库 `EFI/OC/config.plist` 中）：

| Key | Type | Value (Hex) | 说明 |
| :--- | :--- | :--- | :--- |
| `class-code` | `Data` | `00030400` | 将 `040100`（Intel SST/DSP 模式）伪装为标准 HDA `040300` 以便 `AppleHDAController` 匹配 |
| `layout-id` | `Data` | `19000000` | `25`（四扬声器 + 内置麦）；如需切换单主扬声器保底可改为 `18000000`（`24`） |
| `alctcsel` | `Data` | `01000000` | **关键**：将 PCI `0x44`（`TCSEL`）清为 `TC0` 启用 DMA snoop，根治 Lunar Lake 播放一顿一顿的停顿问题 |
| `AFGLowPowerState` | `Data` | `01000000` | 配合 `IdleTimeout = 0` 保持 `0x01` 不停钟且绕开 `AFG=0` 开机无声问题（切勿设为 `00000000`） |

---

## 4. 音质微调说明

Windows 下原厂音色由 `h3cbookapo.dll` + `libTVSDXAudioFilter.dll` + `H3C_OUTPUT_4CH.cfg` 私有 APO 引擎调校；macOS 下的 `layout 25` 为平直四扬声器输出，如需进一步贴近个人听感，可配合免费开源的 [eqMac](https://eqmac.app/) 做系统级 EQ 调校。
