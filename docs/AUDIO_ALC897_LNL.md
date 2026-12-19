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
   - **新增 `ALC897` Layout `26`（默认推荐，四扬声器 + 原厂 APO EQ 调音 + 内置麦 + 零爆音）**：
     - 在 Layout `25` 的基础上，通过 Windows 下 REW Stereo Mix 纯数字环回实测提取 H3C 原厂 APO（`h3cbookapo.dll` + `libTVSDXAudioFilter.dll`）频响曲线（左右声道一致性 `0.04 dB`），将 10 段参量均衡（1×二阶高通 `188.9 Hz` + 9×Peaking EQ，`50 Hz–18 kHz` 拟合误差 `RMSE = 0.185 dB`）+ `-8.0 dB` 前置衰减 + `DspSplineLimiter` 直接写进苹果原生内核 `SoftwareDSP`（`DspVolume` → `DspEqualization32` → `DspGainStage` → `DspSplineLimiter` → `Dsp2To4Splitter` → `Dsp4ChOutput`）；
     - 无需任何第三方后台 EQ 软件（零常驻进程、零虚拟声卡延迟），开箱即得接近 Windows 原厂的饱满分频听感。
   - **新增 `ALC897` Layout `25`（平直四扬声器 + 内置麦 + 零爆音）**：
     - 使用苹果原生 `SoftwareDSP`（`DspVolume` + `Dsp2To4Splitter` + `Dsp4ChOutput`），系统侧呈现为标准的 2 声道「内建扬声器」与「内建麦克风」，底层自动分发至 `0x02`（主扬声器 `Ch 1/2`）与 `0x03`（低音扬声器 `Ch 3/4`），全部 4 个扬声器同步发声且支持原生音量键控制；
     - 彻底移除不存在的 `0x1b` 3.5mm 耳机孔，避免悬空引脚误报耳机插入导致扬声器静音；
     - 内置 **`IdleTimeout = 0`**（对齐 Windows 原厂 `oem11.inf` `ConservationIdleTime=0 / PerformanceIdleTime=0` 策略），亮屏待机时跳过 30 秒空闲掉 `D3` 下电（避免唤醒爆音，0 后台进程、0 定时器开销），整机睡眠时仍正常调用 `setPowerStateToSleep()` 断电。
   - **新增 `ALC897` Layout `24`（备用，仅主扬声器 `0x14` + 内置麦 `0x12`）**：纯单 DAC 2 声道保底布局（同样含 `IdleTimeout = 0`）。
   - **H3C MegaBook 14（`0x193D5001`）专属防爆音 EAPD 上下电时序**（`kern_alc.cpp`，`5e39462` + `bf1d168`）：
     - **消除跑码加载爆音**：`ConfigData` 末尾保持 `0x14/0x15` 静音与 `EAPD` 关闭（`0143b080 0153b080 01470c00`），避免驱动加载阶段外置功放提前上电；
     - **消除睡眠/关机爆音**：在 `performPowerChange(..., to = Sleep)` 掉电到 `D3` 之前，先保存用户真实 `0x14/0x15` 静音状态（`alc-saved-amp14/15`）→ 静音 `0x14/0x15` → 延时 15ms → 关闭 `EAPD (01470c00)` → 延时 40ms，待外置功放完全关断后再令 Codec 落入 `D3`；
     - **消除开机/唤醒首次发声爆音并修复 S0ix 唤醒无声**：无论唤醒进入 `Idle` 还是 `Active` 均触发恢复流程（`bf1d168` 修复此前仅从 `0 → 1 Idle` 唤醒时未重开 `EAPD` 导致 S0ix 醒后无声的问题）——在 `EAPD` 关闭状态下完成 `D3 → D0` 直流偏置充电 → 延时 120ms 充稳 → 静音下打开 `EAPD (01470c02)` → 延时 40ms 功放软启动 → 按 `alc-saved-amp14/15` 精准还原静音状态。后续稳态零延时透传。
   - **`S0ixStandby -s0ixd3` 开机竞态救援（`D3hot → D0` 自动唤醒）**（`kern_alc.cpp`）：
     - 当开机耗时超过 60 秒时，`S0ixStandby` 的 `-s0ixd3` 可能在 `SimpleHDA` 挂载 `AppleHDAController` 前将 `00:1f.3` 提前置入 PCI `D3hot`，导致 `AppleHDAController` 读出 `GCTL=0xFFFF` 并退出。
     - `AppleHDAController::start()` 钩子启动前自动检测 PCI `PMCSR`（`0x54`），若处于非 `D0` 状态则先唤醒回 `D0`（延时 15ms、确保 Memory/BusMaster 与 `TCSEL=TC0`），彻底避免偶发开机音频消失，同时保持 `-s0ixd3` 与 S0ix 睡眠功耗不受影响。

---

## 3. OpenCore `DeviceProperties` 关键配置

在 `DeviceProperties -> Add` 下为 `PciRoot(0x0)/Pci(0x1F,0x3)` 注入以下四项（均已预置在本仓库 `EFI/OC/config.plist` 中）：

| Key | Type | Value (Hex) | 说明 |
| :--- | :--- | :--- | :--- |
| `class-code` | `Data` | `00030400` | 将 `040100`（Intel SST/DSP 模式）伪装为标准 HDA `040300` 以便 `AppleHDAController` 匹配 |
| `layout-id` | `Data` | `1a000000` | `26`（默认：四扬声器 + 原厂 APO EQ）；切换无 EQ 平直四扬声器改 `19000000`（`25`），单主扬声器保底改 `18000000`（`24`） |
| `alctcsel` | `Data` | `01000000` | **关键**：将 PCI `0x44`（`TCSEL`）清为 `TC0` 启用 DMA snoop，根治 Lunar Lake 播放一顿一顿的停顿问题 |
| `AFGLowPowerState` | `Data` | `01000000` | 配合 `IdleTimeout = 0` 保持 `0x01` 不停钟且绕开 `AFG=0` 开机无声问题（切勿设为 `00000000`） |

---

## 4. 音质调校说明

- **默认 Layout `26`**：已将 Windows 下 H3C 原厂 APO 引擎（`h3cbookapo.dll` + `libTVSDXAudioFilter.dll` + `H3C_OUTPUT_4CH.cfg`）的实测传递函数直接烘焙进 `AppleHDA` 内核 `DspEqualization32` 链路中，并串联 `-8.0 dB` `DspGainStage` 与 `DspSplineLimiter` 防削波。
- **自定义需求**：如需关闭内置 EQ 改用第三方软件（如 [eqMac](https://eqmac.app/)）自行调音，只需将 `DeviceProperties` 中的 `layout-id` 改为 `19000000`（Layout `25`）即可切换回纯净平直的四扬声器输出。
