# H3C MegaBook 14 — 屏幕旋转、传感器与原生集成进度同步

**更新时间**：2026-12-09 01:41 (CST)
**设备与系统**：H3C MegaBook 14（Core Ultra 5 228V Lunar Lake `0xBD`，Arc 130V `8086:64a0`，2880×1800 @ 120Hz OLED eDP `DisplayVendorID=0x148f / DisplayProductID=0x1428`），macOS 26.7.3 Tahoe (`Build 25G342`, `MacBookPro16,2`)

---

## 一、已完成并实机验证的里程碑

### 1. 内建屏四向旋转 + 苹果原生旋转（`0° / 90° / 180° / 270°`）
- **驱动**：`/Library/Extensions/IntelXeFB.kext` (v4, AuxKC)
  - 源码隔离在 `/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/`（上游 `/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver` 保持 100% 干净）。
  - 关键改动：Metal 合成旋转（避开 Display 20.00 Tile4 硬件旋转）、`kSlots=12×32MB` 消除 `0xe00002be` 卡顿、`getPixelInformation()` 精确 `rb=w*4` 消除 `VENDOR_BUG / rowBytes too small`、发布 `IOFBProbeOptions = 0x400 (kIOFBSetTransform)`。
  - **实测结果**：`MPDisplay.canChangeOrientation = 1`；苹果原生 `SLSSetDisplayRotation` 对 `0° / 90° / 180° / 270°` 全部返回 **`0`**，带原生黑屏淡入淡出过渡，系统设置 → 显示器「旋转」下拉菜单可原生使用。

### 2. 横屏 & 竖屏全套 2× Retina HiDPI @ 120 Hz（零系统补丁）
- **配置**：`/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428`
  - 根因：原覆盖文件中 `[0..9]` 无标志条目先占位去重，吞掉了排在后面的 `[15..19]` 带 `0x00a00000`（含 `bit 23 = kDisplayModeValidForHiResFlag`）条目，导致 `CoreDisplay` 在竖屏 `1800 < 2048` 时剥掉了全部 2× HiDPI。
  - 修复：重排把 `0x00800000` / `0x00a00000` 置于最前（无需改内核、热重载即生效）。
  - **实测竖屏 2× Retina 模式**（均支持 120 Hz / 60 Hz）：`800×1280`、`900×1440 (px 1800×2880 原生点对点)`、`1050×1680`、`1124×1800`、`1200×1920`。

### 3. `I2C2 (8086:a87a)` 物理双传感器内核驱动 + 原生 macOS 自动亮度
- **驱动**：`/Volumes/OC/EFI/OC/Kexts/LnlI2CSensors.kext` (v4, `Kernel->Add[28]`)
  - 源码：`/Users/yuanshuai/Desktop/others/LnlI2CSensors/`（独立 IOKit kext，0 警告，21/21 宿主单测通过）。
  - **加速度计**：Bosch **BMI323** (`0x69`, `id=0x43`, 2-dummy-byte 16-bit LE 协议, ACPI `ROTM=[0,1,0;-1,0,0;0,0,-1]`)，5 Hz 轮询，`err=0`。
  - **环境光传感器**：Capella/Vishay **CM3218/CM32181** (`0x29`, 100 kHz SMBus, 自动量程)，1 Hz 轮询，`err=0`。
  - **VirtualSMC 1.3.9 原生 ALS 桥接**（[LnlVsmcApi.h](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/LnlVsmcApi.h)）：
    - 注册全套 9 个 SMC ALS 键（`AL! / ALI0 / ALI1 / ALRV / ALV0 / ALV1 / LKSB / LKSS / MSLD`），将 CM3218 毫勒克斯换算为 18.14 定点 lux 上报并触发 `0x2a` 中断；
    - 自动发布 `ACPI0008` 子节点（无需 SSDT），系统自带 `AppleSMCLMU.kext`（`AppleLMUController` + `AmbientLightSensorHID.plugin`）原生挂载。
    - **实测结果**：`HasALC=1`、`ALCEnabled=True`，系统设置 → 显示器已点亮原生「自动调节亮度」开关，`corebrightnessd` 正在主动平滑调光（当前 `debug.intelxefb_bl: 445`）。
  - **S0ix 睡眠验证**：`LnlI2CSensors` 完整实现 `D3hot` 休眠/唤醒，v3 实测 `susp=1/1`、`SLP_S0` 正常驻留，零退化（v4 加 `ACPI0008`/`AppleLMUController` 后建议下次随手再复测一次睡眠）。
  - **调试与热调 sysctl**：
    - `debug.lnlsensors.info` / `accel` / `als` / `poll_ms` / `enabled`
    - `debug.lnlsensors.als_scale`（默认 `8`，范围 `1..100`，免重启热调黑框玻璃透光倍率）
    - 应急 boot-arg：`-lnlsensors_off`（完全停用）、`-lnlsensors_no_vsmc`（仅关闭 VirtualSMC 桥接）

### 4. 顶部菜单栏原生控制组件 `/Applications/MegaBookSensors.app`
- 源码：[MegaBookSensors.m](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/app/MegaBookSensors.m)，内置打包最新 [rotate_display.c](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/tools/rotate_display.c)。
- 功能：
  - 实时显示方向、照度（lux）、亮度、三轴重力；
  - 一键开关自动旋转 / 自动亮度、手动切 `0°/90°/180°/270°`、交换左右竖屏、开机自动启动；
  - 默认走苹果原生 `SLSSetDisplayRotation` + 自动保持横竖屏 2× Retina HiDPI；
  - **智能防打架**：自动检测并尊重在「系统设置 → 显示器」里手动切换的方向；系统原生「自动调节亮度」开启时自动退让给 `corebrightnessd`，关闭时自动接管为 60 Hz 快速无级调光。

---

## 二、当前已安装文件与校验和（SHA-256）

| 组件 | 路径 | SHA-256 (前 16 位) |
|---|---|---|
| `IntelXeFB.kext` v4 | `/Library/Extensions/IntelXeFB.kext` | `b05bfeb41213b272` |
| `LnlI2CSensors.kext` v4 | `/Volumes/OC/EFI/OC/Kexts/LnlI2CSensors.kext` | `b665c862c18e699a` |
| HiDPI 覆盖文件 | `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428` | `124e0e650f24d280` |
| 菜单栏 App | `/Applications/MegaBookSensors.app` | `e9a4b3b01a6351b7` |
| 旋转 CLI（内置） | `/Applications/MegaBookSensors.app/Contents/MacOS/rotate_display` | `61ac3ca2f4a97706` |

### 备份与一键回滚
所有原始备份均保存在 `/Users/yuanshuai/Desktop/others/backups/`：
- `IntelXeFB.kext.bak.pre_rotate` → 回滚脚本：[rollback_rotate_fb.sh](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/scripts/rollback_rotate_fb.sh)
- `config.plist.bak.pre_lnlsensors`（及各时间戳备份）→ 回滚脚本：[rollback_lnlsensors.sh](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/scripts/rollback_lnlsensors.sh)
- `DisplayProductID-1428.bak` → 回滚脚本：[rollback_hidpi_override.sh](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/scripts/rollback_hidpi_override.sh)

---

## 三、待办 / 后续可选方向

1. **v4 睡眠回归复测**（优先级高，1 分钟）：合盖或 `pmset sleepnow` 睡 20 秒唤醒，跑 `sysctl debug.lnlsensors.info` + `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-status.sh`，确认加上 `VirtualSMC` ALS + `AppleLMUController` 后 `susp=1/1` 且 S0ix 仍零退化。
2. **原生自动亮度手感微调（可选）**：
   - 如觉开机偏暗或环境光偏敏感，可免重启调 `sudo sysctl -w debug.lnlsensors.als_scale=12`（调高更亮）或 `4`（调低更暗）；
   - 如更喜欢菜单栏 App 的 60 Hz 快速丝滑响应，直接关掉系统设置里的「自动调节亮度」即可无缝切换。
3. **原生旋转切 90°/270° 后的默认模式**：目前从系统设置点 `90°` 时 macOS 默认落在 `1800×2880 (1×) @ 60Hz`（从菜单栏/自动旋转则会自动切到 `900×1440 (2×) @ 120Hz`）；如需系统设置手动点 `90°` 后也自动切 2× @ 120Hz，可让 `MegaBookSensors` 检测到外部切入竖屏 1× 时自动补切一次 2× @ 120Hz。
4. **下一硬件里程碑（可选）**：`I2C4 (8086:a850)` **Goodix `GXTP7386` 触摸屏**驱动 + 随屏幕旋转同步变换触控坐标。
