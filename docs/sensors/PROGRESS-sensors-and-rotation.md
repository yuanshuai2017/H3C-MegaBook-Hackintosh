# H3C MegaBook 14 — 屏幕旋转、传感器与原生集成进度同步

**更新时间**：2026-12-22 09:16 (CST)
**设备与系统**：H3C MegaBook 14（Core Ultra 5 228V Lunar Lake `0xBD`，Arc 130V `8086:64a0`，2880×1800 @ 120Hz OLED eDP `DisplayVendorID=0x148f / DisplayProductID=0x1428`），macOS 26.7.3 Tahoe (`Build 25G342`, `MacBookPro16,2`)

---

## 一、已完成并实机验证的里程碑

### 1. 内建屏四向旋转 + 苹果原生旋转（`0° / 90° / 180° / 270°`）
- **驱动**：`/Library/Extensions/IntelXeFB.kext` (v8, AuxKC，已实机验证通过)
  - 源码隔离在 `/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/`（上游 `/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver` 保持 100% 干净）。
  - 关键改动：
    - Metal 合成旋转（避开 Display 20.00 Tile4 硬件旋转）、`kSlots=12×32MB` 消除 `0xe00002be` 卡顿、`getPixelInformation()` 精确 `rb=w*4` 消除 `VENDOR_BUG / rowBytes too small`、发布 `IOFBProbeOptions = 0x400 (kIOFBSetTransform)`；
    - **原生 `AppleBacklightDisplay` 挂载 + 双向 `brightness-probe` / `linear-brightness-probe`**：以 `"backlight"` 注册 `IntelXeBacklightHandler` + `getAppleSense()` 返回 `kPanelTFTConnect (2)`，使系统自带 `AppleBacklightDisplay` (`IOProbeScore=3000`) 取代 `AppleDisplay` 挂载，满足 `WindowServer` 沙盒权限；`linear-brightness` 恢复真正线性 nits 映射（消除二次 Gamma 压暗），F1/F2 与原生自动亮度滑块完全实时同步；
    - **v8 原生 `dsyp` 电源状态接口彻底修复空闲半暗与息屏唤醒亮度截断**：在 `IODisplayParameters` 发布 `gIODisplayPowerStateKey` (`"dsyp"`, `0=灭屏 / 1=空闲半暗 / 2=全亮`)——反汇编确认缺省 `"dsyp"` 时 `AppleBacklightDisplay::initPowerManagement()` 会硬编码 `fMaxBrightness=0xFF (255)`，导致唤醒时被截断为 `min(704, 255) = 255`（`33 nits`）；发布 `"dsyp"` 后 `AppleBacklightDisplay` 走原生 `dsyp=0/1/2` 路径，半暗柔和降至当前线性亮度的 25%，唤醒精确 100% 恢复 16-bit `fBlLin`（0 截断、0 漂移），并清理 `flush/commit` 对 `hist` 调试日志的刷屏。
  - **实测结果**：`MPDisplay.canChangeOrientation = 1`；苹果原生 `SLSSetDisplayRotation` 对 `0° / 90° / 180° / 270°` 全部返回 **`0`**，带原生黑屏淡入淡出过渡；`AppleBacklightDisplay` 原生在线，`dsyp=2`，`DisplayServicesGetBrightness` 与 `DisplayServicesGetLinearBrightness^(1/2.2)` 精确一致，空闲半暗与息屏唤醒 100% 精确恢复原亮度，沙盒 0 报错。

### 2. 横屏 & 竖屏全套 2× Retina HiDPI @ 120 Hz（零系统补丁）
- **配置**：`/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428`
  - 根因：原覆盖文件中 `[0..9]` 无标志条目先占位去重，吞掉了排在后面的 `[15..19]` 带 `0x00a00000`（含 `bit 23 = kDisplayModeValidForHiResFlag`）条目，导致 `CoreDisplay` 在竖屏 `1800 < 2048` 时剥掉了全部 2× HiDPI。
  - 修复：重排把 `0x00800000` / `0x00a00000` 置于最前（无需改内核、热重载即生效）。
  - **实测竖屏 2× Retina 模式**（均支持 120 Hz / 60 Hz）：`800×1280`、`900×1440 (px 1800×2880 原生点对点)`、`1050×1680`、`1124×1800`、`1200×1920`。

### 3. `I2C2 (8086:a87a)` 物理双传感器内核驱动 + 原生 macOS 自动亮度
- **驱动**：`/Volumes/OC/EFI/OC/Kexts/LnlI2CSensors.kext` (v6, `Kernel->Add[28]`)
  - 源码：`/Users/yuanshuai/Desktop/others/LnlI2CSensors-macOS/LnlI2CSensors/`（独立 IOKit kext，0 警告，28/28 宿主单测通过）。
  - **加速度计**：Bosch **BMI323** (`0x69`, `id=0x43`, 2-dummy-byte 16-bit LE 协议, ACPI `ROTM=[0,1,0;-1,0,0;0,0,-1]`)，5 Hz 轮询，`err=0`。
  - **环境光传感器**：Capella/Vishay **CM3218/CM32181** (`0x29`, 100 kHz SMBus, 自动量程)，1 Hz 轮询，`err=0`。
  - **VirtualSMC 1.3.9 原生 ALS 桥接**（[LnlVsmcApi.h](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/LnlVsmcApi.h)）：
    - 注册全套 9 个 SMC ALS 键（`AL! / ALI0 / ALI1 / ALRV / ALV0 / ALV1 / LKSB / LKSS / MSLD`），将 CM3218 毫勒克斯换算为 18.14 定点 lux 上报并触发 `0x2a` 中断；
    - 自动发布 `ACPI0008` 子节点（无需 SSDT），系统自带 `AppleSMCLMU.kext`（`AppleLMUController` + `AmbientLightSensorHID.plugin`）原生挂载。
    - **实测结果**：`HasALC=1`、`ALCEnabled=True`，系统设置 → 显示器已点亮原生「自动调节亮度」开关，`corebrightnessd` 正在主动平滑调光（当前 `debug.intelxefb_bl: 445`）。
  - **S0ix 睡眠验证**：`LnlI2CSensors` v4 与 `LnlI2CTouch` v2 同时加载下实测 `susp=1/1, err=0`，`S0ixStandby` 正常进入 `Sleep type 7` 并记录硬件 `SLP_S0` 驻留（`6.00 s`），零阻塞、零退化。
  - **调试与热调 sysctl**：
    - `debug.lnlsensors.info` / `accel` / `als` / `poll_ms` / `enabled`
    - `debug.lnlsensors.als_scale`（默认 `3`，范围 `1..100`，免 `sudo` 热调黑框玻璃透光倍率）、`debug.lnlsensors.als_min_lux`（默认 `2`，范围 `0..100`，防遮挡/暗室掉到 0% 黑屏）与 `debug.lnlsensors.als_max_lux`（默认 `600`，`0` 为不限，免 `sudo` 热调，防止窗边强光下手动降亮度时 macOS `DisplayALSManager` 算出负截距 `Bl1` 导致瞬间全黑）；修改后立即刷新 `ALV0` 并触发 `SmcEventALSChange`
    - 应急 boot-arg：`-lnlsensors_off`（完全停用）、`-lnlsensors_no_vsmc`（仅关闭 VirtualSMC 桥接）

### 4. 顶部菜单栏原生控制组件 `/Applications/MegaBookSensors.app`
- 源码：[MegaBookSensors.m](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/app/MegaBookSensors.m)，图标：[AppIcon.icns](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/app/AppIcon.icns)（源图 [AppIcon_1024.png](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/app/AppIcon_1024.png)），内置打包最新 [rotate_display.c](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/tools/rotate_display.c)。
- 功能：
  - 顶部菜单简洁实时概览（方向、光线 lux、亮度、调光模式、触摸屏状态）；
  - 中文分项「硬件与驱动状态」弹窗（重力 / 光线 / 触摸屏 / OLED 背光状态与休眠统计 + 一键「复制原始调试信息」）；
  - 一键开关自动旋转 / 自动亮度（直接联动 macOS 原生开关） / **启用触摸屏 (`⌘T`)**、手动切 `0°/90°/180°/270°`、交换左右竖屏、开机自动启动；
  - 默认走苹果原生 `SLSSetDisplayRotation` + 自动保持横竖屏 2× Retina HiDPI + 实时同步旋转角度到 `debug.lnltouch.rotation`；
  - **智能防打架**：自动检测并尊重在「系统设置 → 显示器」里手动切换的方向；系统原生「自动调节亮度」关闭时彻底保持手动不再偷偷接管；如偏好 60 Hz 快速无级调光，可在「高级选项」中显式开启「使用 App 60Hz 快速调光」。

### 5. `I2C4 (8086:a850)` Goodix `GXTP7386` 触摸屏 + 主动触控笔内核驱动
- **驱动**：`/Volumes/OC/EFI/OC/Kexts/LnlI2CTouch.kext` (v5.1, `Kernel->Add[29]`)
  - 源码：`/Users/yuanshuai/Desktop/others/LnlI2CTouch/`（独立 IOKit + `IOHIDDevice` + `VoodooInput` MT2 混合桥接 kext，0 警告，45/45 宿主单测通过）。
  - **硬件**：Goodix `GXTP7386` (`0x27C6:0x0121`, I2C4 `0x5d @ 400 kHz`, HID-over-I2C `wHIDDescRegister=0x0001`, 871B 报告描述符，支持 10 点电容触控 + 4096 级压感/倾斜主动笔)。
  - **传输与稳定性**：自适应动态长度轮询（空闲 16 ms / 85 µs 窥探、触控 8 ms），v4 实测 `voodoo=1, pkt=7334, disp=1473, err=0`，原生多指手势实测可用。
  - **S0ix 睡眠验证**：完整 `D3hot` 休眠/唤醒 + 睡眠前发 HID `SET_POWER SLEEP` 与 MT2 干净抬指复位 / 唤醒恢复 `ON`，实测 `susp=1/1, err=0`，`S0ixStandby` 正常进入 `SLP_S0`（`6.00 s`）。
  - **v5.1 iPad 风格单指惯性滚动 + 原生 `VoodooInput` 多指手势（已装入 OC EFI 并实机验证通过）**：
    - **单指（iPad 模式，`debug.lnltouch.one_finger_scroll=1` 默认开启）**：
      - 轻点 = 左键点击（支持双击坐标吸附：`450 ms / 7.4 mm` 内第 2/3 下自动吸附到第 1 下精确像素且附带 `6 ms` 真实按键时长，确保 macOS 与 Electron 标题栏一次双击必中）；
      - 落指直接滑动 = 合成等距双指位移经 `VoodooInput` → `AppleMultitouchDriver` 驱动**原生惯性滑行 + 回弹滚动**（恒定间距 2800 防止误触发捏合，支持四向旋转与系统自然滚动方向）；
      - 按住停顿 `≥ 230 ms` 再拖，或轻点一次 `300 ms` 内再次按住拖（Tap-and-Drag）= **左键拖拽**（拖窗口/拉进度条/划选文字）；
      - 原地长按 `650 ms` = 右键菜单；
      - 可在菜单栏一键免重启切换回「鼠标单指拖拽模式」。
    - **2–5 指原生 MT2 手势**：子服务 `LnlTouchMt2Nub` (`VoodooInputSupported = true`, `16000×10000` 16:10) 对接 `VoodooInput 1.1.6` → `AppleMultitouchDriver`（[LnlVoodooInputApi.h](file:///Users/yuanshuai/Desktop/others/LnlI2CTouch/LnlVoodooInputApi.h)），支持双指缩放/轻点右键与三/四/五指全部系统触控板手势，与「系统设置 → 触控板」实时同步，并修复 `fMt2Dispatched` 帧计数统计。
    - **主动触控笔**：始终保持原生精确左/右键书写与拖拽。
  - **调试与应急 sysctl / boot-arg**：
    - `debug.lnltouch.info` / `last` / `rdesc` / `rotation` / `enabled` / `mt2` / `one_finger_scroll` / `swap_90_270` / `natural_scroll` / `poll_ms`
    - 应急 boot-arg：`-lnltouch_off`（完全停用）、`-lnltouch_no_mt2`（仅关闭 VoodooInput MT2 桥接）；回滚脚本：[rollback_lnltouch.sh](file:///Users/yuanshuai/Desktop/others/LnlI2CTouch/scripts/rollback_lnltouch.sh)

---

## 二、当前已安装文件与校验和（SHA-256）

| 组件 | 路径 | SHA-256 (前 16 位) |
|---|---|---|
| `IntelXeFB.kext` v8 | `/Library/Extensions/IntelXeFB.kext` | `861b7af8b312401e` |
| `LnlI2CSensors.kext` v6 | `/Volumes/OC/EFI/OC/Kexts/LnlI2CSensors.kext` | `b3b70556d268c21e` |
| `LnlI2CTouch.kext` v5.1 | `/Volumes/OC/EFI/OC/Kexts/LnlI2CTouch.kext` | `03b5dd01118350a6` |
| HiDPI 覆盖文件 | `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428` | `124e0e650f24d280` |
| 菜单栏 App | `/Applications/MegaBookSensors.app` | `c199081b98e0b572` |
| 菜单栏 App 图标 | `/Applications/MegaBookSensors.app/Contents/Resources/AppIcon.icns` | `bae143f4b906f756` |
| 旋转 CLI（内置） | `/Applications/MegaBookSensors.app/Contents/MacOS/rotate_display` | `61ac3ca2f4a97706` |

### 备份与一键回滚
所有原始备份均保存在 `/Users/yuanshuai/Desktop/others/backups/`：
- `IntelXeFB.kext.bak.pre_rotate` → 回滚脚本：[rollback_rotate_fb.sh](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/scripts/rollback_rotate_fb.sh)
- `config.plist.bak.pre_lnlsensors`（及各时间戳备份）→ 回滚脚本：[rollback_lnlsensors.sh](file:///Users/yuanshuai/Desktop/others/LnlI2CSensors/scripts/rollback_lnlsensors.sh)
- `config.plist.bak.pre_lnltouch`（及各时间戳备份）→ 回滚脚本：[rollback_lnltouch.sh](file:///Users/yuanshuai/Desktop/others/LnlI2CTouch/scripts/rollback_lnltouch.sh)
- `DisplayProductID-1428.bak` → 回滚脚本：[rollback_hidpi_override.sh](file:///Users/yuanshuai/Desktop/others/IntelXeFB-rotate/scripts/rollback_hidpi_override.sh)

### 独立开源仓库与 GitHub 同步
- **传感器 + 触摸屏 + 菜单栏 App**：https://github.com/yuanshuai2017/LnlI2CSensors-macOS（本地 `/Users/yuanshuai/Desktop/others/LnlI2CSensors-macOS`，分支 `main`，commit `45e971d`，MIT License；含 `LnlI2CSensors/`、`LnlI2CTouch/`、`MegaBookSensorsApp/`、`overrides/`、`test.sh` 73/73 宿主单测及跨机型移植指南）。
- **显卡四向旋转 + 原生背光分支**：https://github.com/yuanshuai2017/intel-gpu-macos-driver/tree/lnl-130v-rotate-backlight（本地 `/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver`，基于 `lnl-130v-typec-display @ 20930b0` 拉出独立分支 `lnl-130v-rotate-backlight`，commit `a5213cc`，2156/2156 单测通过，原 `lnl-130v-typec-display` 与 PR 分支零污染）。

---

## 三、待办 / 后续可选方向

1. **v6 + `AppleBacklightDisplay` 睡眠回归复测（可选，1 分钟）**：合盖或 `pmset sleepnow` 睡 20 秒唤醒，跑 `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-status.sh` 与菜单栏状态弹窗，确认挂上 `AppleBacklightDisplay` 后 S0ix 与唤醒亮度恢复仍零退化。
2. **原生自动亮度手感微调（可选）**：
   - 如觉环境光偏暗或偏亮，可免重启调 `sudo sysctl -w debug.lnlsensors.als_scale=12`（调高更亮）或 `4`（调低更暗）；
   - 如更喜欢菜单栏 App 的 60 Hz 快速丝滑响应，可在菜单栏「高级选项 → 使用 App 60Hz 快速调光」显式开启。
3. **原生旋转切 90°/270° 后的默认模式（可选）**：目前从系统设置点 `90°` 时 macOS 默认落在 `1800×2880 (1×) @ 60Hz`（从菜单栏/自动旋转则会自动切到 `900×1440 (2×) @ 120Hz`）；如需系统设置手动点 `90°` 后也自动切 2× @ 120Hz，可让 `MegaBookSensors` 检测到外部切入竖屏 1× 时自动补切一次 2× @ 120Hz。
