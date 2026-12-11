# Intel Arc 130V（Lunar Lake `8086:64a0`）驱动项目状态汇总

> **更新日期**：2026-12-10  
> **目标硬件**：H3C MegaBook 14（`SU V2.0`，Insyde BIOS `V500R001B01D019`）· Intel Core Ultra 5 228V（Lunar Lake `model 0xBD`，4P + 4 LP-E，32 GB LPDDR5X-8533）· Intel Arc 130V（Xe2_LPG Graphics `20.04` / Media `20.00 rev 4` / Display `20.00`）· 14" EDO OLED `2880×1800 @ 120/60 Hz`（eDP DSC，`10..507 nits`）+ Type-C 外接 `G72 Max` `2560×1440 @ 60/120/144/165/180/200 Hz` & `S24e-20` `1920×1080 @ 75 Hz`  
> **目标系统**：macOS 26.7.3 Tahoe（`Darwin 25.6.0`），SMBIOS `MacBookPro16,2`  
> **驱动子仓**：`https://github.com/yuanshuai2017/intel-gpu-macos-driver`（PR #17 基线分支 `origin/lnl-130v` @ `d2f86de` / `origin/pr/lunar-lake` @ `4602fad` 保持不动；Type-C 外接显示分支 `origin/lnl-130v-typec-display` @ `bafb99f`；内屏 4 向旋转与原生背光分支 `origin/lnl-130v-rotate-backlight` @ `d28bed6`；仅推送 `origin`，禁止推送 `upstream`）  
> **通用 HiDPI 独立仓**：`https://github.com/yuanshuai2017/universal-macos-hidpi`（`main` @ `1139ecb`）

---

## 1. 当前进度与状态摘要

- **最新 Commit**：
  - **内屏旋转与原生背光分支（叠在 `typec-display` 之上）**：`d28bed6`（`origin/lnl-130v-rotate-backlight`，基于 `bafb99f` 1-commit 干净叠加）—— 新增 **内屏 4 向旋转（0°/90°/180°/270°，Metal 合成 + `SLSSetDisplayRotation` 返回 0 + 竖屏 HiDPI 有效标志）与原生 `AppleBacklightDisplay`（`IOProbeScore=3000`）/ 真线性亮度曲线 / 原生 `dsyp` 休眠半暗亮度精准恢复**
  - **外接显示分支**：`bafb99f`（`origin/lnl-130v-typec-display`，基于 `d2f86de` 切出）—— 新增 **Lunar Lake Display 20.00 通用 Type-C DP Alt Mode 外接显示器完整支持（Pipe B + C20 PHY + PICA/FIA、60–200 Hz 多刷新率切换、`kMaxBProg=512` 修复高刷多档显示器如 G72 Max 6 刷新率 202 timing 截断并解锁 5 格原生苹果 Retina 图标 `bafb99f`、热重启释放 UEFI 残留 TC PHY 占用 + PICA HPD IRQ 双重复位 `b890392`、带坞冷/热启与热插拔、双屏 S0 Deep Idle + Display DC9 + `GFX0` PCI D3hot 完整休眠秒醒 `20930b0`、Pipe B 硬中断 VBLANK + 零拷贝翻页 + 原生 256×256 硬件光标、多屏 `surfvram_wsfull` 与 `NVMTL` 4K HiDPI 中间层同步阻塞根治，以及通用一键多屏 `hidpi.sh` `827ec92`）**
  - **PR #17 合并基线分支**：`d2f86de`（`origin/lnl-130v`，同步 `origin/pr/lunar-lake` @ `4602fad`）保持不动——上游作者已将 PR #17 与 S0ix/DC9/D3hot 更新整合进 `0.1.8` 之后的集成分支，待合入 `upstream/main` 后开展清单验收并依次 rebase 提后续 PR
- **核心版本**：`IntelXe.kext` `0.1.7`（含多屏 `surfvram_wsfull` 遍历修复 + LNL 默认 `tlb_inring=2` + `GFX0` PCI D3hot + 共享 Flat-CCS `surfvram_ccs=1` + Media VCS0 PG）· `IntelXeFB.kext` `0.1.7`（`sha256: 3b8e4d23edc93db1`，含内屏 4 向旋转 + 原生 `AppleBacklightDisplay`/`dsyp` + Type-C Pipe B `kMaxBProg=512` + C20 PHY + 高刷零拷贝翻页 + 双屏硬件光标 + Phase 4 DC9 + DMC v2.29 + DC6）· `NMXAccel.kext` `0.1.7`（含多头 `gNmxScan[16]` / `gNmxPresented[32]` + `surfvram`/scanout 互斥）· `HybridPM.kext` `0.1.7`（含 `Package_Control` 修复 + LNL 默认 `epp=64`）· `NVMTLDriver`（含 12 槽 scanout + `g_ws_surf` 128 槽写追踪修复 + `3d5bd1f` + Safari `nvmtl_companion`）
- **核心状态总览**：**桌面 Metal 硬件加速、2.8K 120Hz OLED 内屏（含 4 向旋转 + 原生 `AppleBacklightDisplay` / `dsyp` 背光）+ Type-C 外接 1080p/2K 高刷（最高 200Hz）原生 Retina 图标 HiDPI 双屏（含带坞冷/热启、热插拔、双屏 S0 Deep Idle + DC9 + `GFX0` PCI D3hot 休眠秒醒、双屏硬件光标、100% Phase 4 零拷贝翻页）、全格式视频硬解/硬编（含 Safari 4K 零拷贝硬解）均已达成日常可用（零 `CAT/fault/ban/TDR`）**

### 已完成并实机冷启验证的功能
| 模块 | 状态 | 关键提交与实测指标 |
| --- | --- | --- |
| Primary GT 20.04 + Metal 桌面合成与共享/私有 Flat-CCS | ✅ 稳定 | GuC `70.72.1` + `surfvram=2` + `sys_flat_ccs=2` + **跨进程共享 Tile4 + Flat-CCS（`I915_FORMAT_MOD_4_TILED_LNL_CCS`、默认开启 `debug.intelxe.surfvram_ccs=1`）** + **沙盒安全私有 Flat-CCS（`QUERY_IGPU_CCS`）** + `svpark`；无需重编 Mesa，全桌面 **100%** 实时 Tile4 命中 `T4C` 且沙盒浏览器/Electron 私有渲染目标同步命中 Flat-CCS，6×4K 合成有效带宽提升 **`+28%–43%`**（`57.9–62.0` vs `43.3–45.2 GB/s`），像素 0 误差；Edge MotionMark 1.3.1 **`1335.81 @ 90fps`**；`CAT/fault/ban/TDR/EBUSY = 0` |
| Media GT 20.00（硬解 + 硬编 + 1200 MHz） | ✅ 稳定 | `6ba08a3` + `4fed5ca` + `5ca1c0c`：VCS0 + HuC `9.4.13` + GSC `cv104.1.0` 冷启自加载，GSCCS0 + PXP 4.3 认证通过；解锁 1200 MHz 满频与 `vcs_flush_ccs=7`；HEVC VBR 硬编+硬解实测 **`108.8 fps`**；H.264 / HEVC / AV1 / VP9 硬解全支持，Edge B 站 4K60 无花点 |
| OLED 2.8K 120Hz 显示、背光与 Display 20.00 省电 | ✅ 稳定 | `f5b36c0` + `e0ba73e` + `4175003`：2880×1800 @ 120/60 Hz HiDPI、硬件光标、10-bit Gamma、`x^2.2` 感知背光；开机加载 `xe2lpd_dmc.bin v2.29`、关闭无用 `PW_2/PW_B/PW_C`（`CTL2: 0xfc0f -> 0x0c03`）、默认开启 **DC6 + 空闲 VBLANK 动态屏蔽** + Media 20.00 `VCS0 PG (0x1a)`；亮屏 eDP PSR1 默认设为 `0`（根治 120 Hz DSC OLED `DPCD 0x0071=0x00` 下 PSR1 Link-Off 高频退出重训引发的偶发下半屏闪花，仍支持 `intelxefb_psr=1/2` 且自动使用 `2500µs` 安全训练时序）；支持完整 C10 PHY + 2-engine DSC 1.2 + PPS0 运行期/休眠 modeset（`debug.intelxefb_link=0/3`，0 MsgBus 错误、0 underrun） |
| 跨进程多窗口防闪屏与 WebGL2 着色器修复 | ✅ 稳定 | `dcb1d2a`：`nvmtl_isync_list` 64 槽内联 + 动态扩容，根治 `surfvram=2` 下切换窗口时 Electron/Chromium（Antigravity/QQ/网易云）背景层闪屏；`metal2vulkan` 修复 `array<sampler, 1>` 与 helper 内联 `splat (...)`，解决 ANGLE Metal WebGL2 Three.js 阴影贴图（`agenthud.cn` 等）`GL_CONTEXT_LOST_KHR` 白屏 |
| 启动台 & Dock 动画流畅度优化 | ✅ 稳定 | `3d5bd1f`：`nvmtl_fo_partition` 轴对齐四边形快路径 + 16-tri SSE2 超包围盒（`quad128` 6.7× / `grid16x8` 10.1× / 曲面网格 2.4× 提速）；`nvmtl_privpark` 支持 `1..16` 级 mipmap 私有渲染目标复用，消除 Tahoe 毛玻璃每帧 BO/CCS/TLB 抖动 |
| Safari Metal + 4K 硬件视频解码 | ✅ 稳定 | `NVMTLDevice.m` 改用 `nvmtl_companion()` 加载 SSV 内解码库 + `nvmtl_vk.c` 沙盒拒绝缓存；一键脚本 `user/tools/install-safari-ssv.sh`（CI 自动打包预改写 `@loader_path` 解码库与 `sigcheck`）；实测 `com.apple.WebKit.GPU` 4K H.264 Vulkan Video 直解 **1147 帧 / 0 CPU copy / 0 errors**，`VCS0` 中断 `3172`，`CAT/fault/ban/TDR = 0` |
| S0 Deep Idle 整机休眠唤醒（Phase 4 DC9 + `GFX0` PCI D3hot） | ✅ 稳定 | `ca6e41a` + `a72f23e` + `4175003`：配合 XNU 原生 Deep Idle（`IOPMSystemSleepType = 7`）+ `S0ixStandby.kext` + `SSDT-LID-FIX.aml`；**默认开启 Display 20.00 DC9（`debug.intelxefb_dc9=1`，可由 `intelxefb_dc9=0` 退回 S0i2.1）+ `GFX0` PCI D3hot（`debug.intelxe.suspend_d3hot=1`，门控 `No_Soft_Reset==1` 且可由 `intelxe_suspend_d3hot=0` 退回）**；`IntelXe` 休眠前执行 `XE2_GLOBAL_INVAL (0xb404)` 刷净 L2/L3/Flat-CCS、软复位 GT0 + Media GT1 GuC 并入 D3hot，唤醒切回 D0 重载 GT0/Media GuC + HuC/GSC + 1200 MHz；`IntelXeFB` + `IntelXeLink` 完整下电 Pipe A / 2-engine DSC 1.2 / C10 PHY / eDP `PPS0`（含 500 ms T12 保护）/ CDCLK / DBUF / `PW_A` / `PW_1` / `PICA` 进入 DC9（`PW_CTL2=0x0`、`DC_STATE_EN=0x8`、`PICA=0x0`），唤醒全套恢复并重写 Intel Source OUI `{0x00, 0xAA, 0x01}` 至 `DPCD 0x0300` 保证 OLED 亮度调节正常；**13.2 分钟（794 s）纯电池合盖实测（0 DarkWake）**：`SLP_S0 791.10 s (99.6%)`、`S0i2.1 790.88 s (99.6%)`、`CC7/C10 99%`、电量 `74% -> 74%`（未掉 1%），**纯睡眠功耗从早期 PC10-only 的 `~3.8–3.9 W` → PSR1+DC6 的 `~1.6–1.8 W` 降至 `~1.0 W`（`< 2%/小时`，累计降低近 3 W）**；开盖秒醒 modeset `221 ms`、`0 PHY errors / 0 timeouts / underrun none`、OLED 亮度 0 错误、零下半屏闪花、零 `CAT/fault/ban/TDR`；GPU/Display 侧 14 组 LNL PMC 位全部变 `1` |
| CPU 混合核电源管理 & 直通提交优化 | ✅ 稳定 | `d2f86de`：`HybridPM.kext`（`0xBD` Lunar Lake P+LP-E 核支持）修复 `MacBookPro16,2` SMBIOS 下 XCPM 写 `MSR 0x774 bit 42 (Package_Control)` 导致 `setRatio()` 100% 跳过的缺陷，改为每核自主 HWP（P 核 `4/52/0/64`、E 核 `4/35/0/64`）并支持 sysctl 实时 `rendezvous`；针对 12 W 无风扇机身实测 LNL 默认 `epp=64`（`hpmepp=` 可覆盖），相比 `epp=0` 在更低整包功耗（`10.1` vs `10.6 W`）下 P 核突发 `+470 MHz`（`2.48 -> 2.96 GHz`）、E 核 `+480 MHz`；`IntelXe.kext` 在核显侧默认启用 `tlb_inring=2`（`intelxe_tlb_inring=` 可覆盖），99%+ 提交走硬件 ring `MI_SEMAPHORE_WAIT` 保持直通；严守原厂无风扇 `12 W PL1 / 25 W PL2` BIOS 墙不干预，配合 `idlehalt=0` |
| Type-C 外接显示（Display 20.00 Pipe B + C20 PHY + 双屏高刷 HiDPI + 双屏休眠） | ✅ 稳定（冷/热启、热插拔、双屏 DC9 休眠秒醒全通） | `1be858e` + `b890392` + `827ec92` + `20930b0` + `bafb99f`（`origin/lnl-130v-typec-display`）：通用 Type-C DP Alt Mode（Pin D 2-lane + USB 3.1 / Pin C,E 4-lane）+ C20 PHY MsgBus PLL/VDR + PICA HPD 中断 + `PW_2/PW_B` 电源域；**`bafb99f` 将 Pipe B 可编程 timing 槽位 `kMaxBProg` 从 128 提至 512（对齐 Pipe A）**，根治多刷新率高刷屏（如 `G72 Max` `60/120/144/165/180/200 Hz` 共 202 timing）截断导致丢失 `imgWidth/Height` 克隆模式与 HiDPI 原生图标失效的问题；实机验证 `G72 Max` `2560×1440 @ 60–200 Hz`（5 格原生苹果 Retina 缩放方块）与 `Lenovo S24e-20` `1920×1080 @ 75 Hz`（自动剥离 CTA-861 HDMI-TV EDID 并保留 75Hz DTD，4 格原生 Retina 方块 `hqChiclets=1`）；**热重启带坞黑屏已根治**（`b890392`：启动释放 UEFI GOP 残留 `TC_PHY_OWNERSHIP` + `GEN3_IRQ_RESET` 风格双清 `PICAINTERRUPT_IIR`/`SDEIIR`）；**双屏 S0 Deep Idle + DC9 休眠唤醒已实测通过**（`20930b0`：休眠前 `4 ms` 断 Pipe B + 释放 TC PHY 不误开 DC6，`69 ms` 进 DC9 `PW_CTL2=0x0 / DC_STATE_EN=0x8 / PICA=0x0`；36s 实测 `GT0 RC6 35.88s (99.2%)`、`Media MC6 35.89s (99.2%)`、`GFX0 PMCSR 0x0008->0x000b(D3hot)->0x0008`；唤醒后内屏 OLED `161 ms` + 外接 `S24e-20` `153 ms` 自动恢复，DarkWake 静默、`0 PHY errors / 0 underrun / 0 CAT/fault/ban/TDR`）；Pipe B 硬件 VBLANK 中断 + 独立 GGTT 零拷贝翻页 + 原生 256×256 ARGB 硬件光标 + 多屏 `surfvram_wsfull`/`NVMTL` 128 槽写追踪修复（Phase 4 达 **40,000/40,000 = 100%**） |
| 内屏 4 向旋转 & 原生 `AppleBacklightDisplay` / `dsyp` 背光 | ✅ 稳定 | `d28bed6`（`origin/lnl-130v-rotate-backlight`，基于 `bafb99f`）：支持 0°/90°/180°/270° 内屏旋转（Metal 合成、`kSlots=12×32MB` GGTT 窗口、竖屏精确 `rowBytes`、`kDisplayModeValidForHiResFlag` 保持竖屏 HiDPI 有效、`IOFBProbeOptions kIOFBSetTransform` 使 `SLSSetDisplayRotation` 返回 0，可由 `-intelxefb_norotate` 关闭）；预启动注册 `backlight` handler + `getAppleSense() kPanelTFTConnect` 原生挂接 `AppleBacklightDisplay`（`IOProbeScore=3000`），满足 WindowServer 沙盒探针；真线性 `linear-brightness` 双向无副作用映射修复系统设置亮度条同步与 ALS 曲线锚点；暴露原生 `dsyp` 电源状态（0=关/1=半暗/2=亮），唤醒精准恢复 16-bit 原亮度（消除半暗唤醒被钳死在 `255/1024 = 33 nits` 的问题） |
| 通用 macOS 一键 HiDPI 工具（跨显卡 / 台式机多屏） | ✅ 独立开源 | `1139ecb`（`https://github.com/yuanshuai2017/universal-macos-hidpi`）：独立开源 `universal-hidpi.sh`，支持 WhateverGreen（Intel 核显 / AMD 独显）、IntelXeFB 与白苹果；支持无内屏台式机与多屏按编号单选/多选（`--head 0` / `--head 0,2` 及交互菜单）、自动对齐 `MonitorPanel` 分桶解锁原生苹果 Retina 缩放方块、CTA-861 EDID 修复（含 `--no-edid-patch`）、防 `E2BIG` 临时缓存与自动备份还原 |
| GitHub Actions CI | ✅ 全绿 | 锁定 `linux-firmware 20261019`、自动拉取 LNL GuC/HuC/GSC、跑全套 9 组宿主机单测与 `devices.py`、自动打包 `EFI-Kexts.zip` + `macOS-Runtime.zip`（含一键 `safari-ssv/` 安装包）+ `SHA256SUMS.txt` |

### 已知问题与限制
1. **S0 Deep Idle 待机已达成理想日常水平（`~1.0 W` / `< 2%/小时`，S0i2.1 99.6%）**：
   - GPU / Display 侧已 100% 完成（Phase 4 DC9 + `GFX0` PCI D3hot 默认开启，14 组 LNL PMC 映射中所有 GPU/Display 相关位全部变 `1`）；合盖 `_LID` 已由平台侧 `SSDT-LID-FIX.aml` 修复。
   - 平台侧继续深挖 `S0i2.2` 需向 IOM 写 `TD3C=1`（TCSS D3cold），存在影响 `TXHC (00:0d.0)` Type-C 唤醒恢复的风险，且 `XHCI._PS3` 会引入每 6.00 s 一次 DarkWake；当前 `S0i2.1 + DC9 (~1.0 W)` 性价比与稳定性最优，暂不冒风险强开 TCSS D3cold。
2. **Safari / WebKit 硬解与 Metal 加速（✅ 已完成，可选一键 SSV 安装）**：
   - 已修复 `NVMTLDevice.m` 写死 `/Library/GPUBundles` 路径的问题并在 SSV bundle 中打包 `@loader_path` 解码库；其他机器仅需 `sudo ./safari-ssv/install-safari-ssv.sh --apply` + 重启即可启用（macOS OTA 系统更新后需重跑一次）。
3. **命令行 `ffmpeg` / VideoProc 首次 VideoToolbox 探测**：
   - 因 macOS 15/26 限制第三方 `/Library/Video/Plug-Ins` 签名，编解码器在 `NVMTLDriver` 加载时动态注册；纯 CLI 进程首帧需预加载 `libmtl_preload.dylib` 提前触发 `MTLCreateSystemDefaultDevice()`（GUI 应用如 OBS/Edge/QuickTime/IINA 无此问题）。
4. **外接显示器（Type-C DP / HDMI，✅ 主体、热插拔、带坞冷/热启、高刷 5 格 Retina HiDPI 与双屏 DC9 休眠唤醒已全部实机通过）**：
   - 已在 `origin/lnl-130v-typec-display`（`bafb99f`）完整实现并实机验证 `G72 Max` `2560×1440 @ 60–200 Hz`（`kMaxBProg=512`，5 格原生 Retina 图标）与 `S24e-20` `1920×1080 @ 75 Hz`（4 格原生 Retina 图标）、零拷贝翻页、Pipe B 硬件光标、带坞冷/热启、热插拔以及带坞 S0 Deep Idle + DC9 + `GFX0` PCI D3hot 完整休眠秒醒。
5. **共享 IOSurface Tile4 + Flat-CCS 压缩（✅ 已完成）**：默认开启（`debug.intelxe.surfvram_ccs=1`，支持运行期 `=0` 或 `-intelxe_nosurfvramccs` 关闭）；复用上游 0.1.7 Mesa ANV 原生 `I915_FORMAT_MOD_4_TILED_LNL_CCS` 能力，无需重编 Mesa。
6. **方向传感器自动旋转（🚧 进行中）**：`IntelXeFB` 内屏 4 向旋转（`d28bed6`，命令行 `SLSSetDisplayRotation`）已就绪；传感器侧自动联动仍在开发中。

### 下一步计划
1. 待上游将 `0.1.8` 之后的集成分支合入 `upstream/main` 后，在 228V / Arc 130V 上验收作者清单（异步 GSC 加载含/不含 `lnl_gsc_1.bin`、延迟 `boPut` 与 pool reaper、`sys_flat_ccs=2`、`Wa_18037818876`/DSC 阈值、`debug.intelxe.gpgpu_preempt=0` vs `3`）。
2. 验收通过后，基于最新 `upstream/main` 依次 rebase 并提交两个干净的后续 PR：① `lnl-130v-typec-display`（Type-C 外接 + 热插拔 + 双屏 S0ix + `kMaxBProg=512` + HiDPI）；② `lnl-130v-rotate-backlight`（4 向内屏旋转 + 原生 `AppleBacklightDisplay` / `dsyp` 背光）。
3. 补齐方向传感器联动自动旋转，以及可选补充测试（睡前拔坞 / 睡后插坞、`G72 Max` 高刷双屏休眠长测）。

---

## 2. 待同步产物清单

### A. 需放入总仓 `EFI/OC/Kexts/` 的内核驱动（OpenCore 注入）
| 源产物完整绝对路径 | 总仓目标路径 | 说明 |
| --- | --- | --- |
| `/Users/yuanshuai/Desktop/intel-arc130v/out/IntelXe.kext` | `EFI/OC/Kexts/IntelXe.kext` | Primary GT 20.04 + Media GT 20.00（内嵌 LNL GuC `70.72.1` + HuC `9.4.13` + GSC `cv104.1.0`），`CFBundleVersion 0.1.7` |
| `/Users/yuanshuai/Desktop/intel-arc130v/out/HybridPM.kext` | `EFI/OC/Kexts/HybridPM.kext` | Lunar Lake (`0xBD`) 混合核电源管理驱动，`CFBundleVersion 0.1.7`（依赖 `Lilu.kext`） |

> **重要**：`IntelXeFB.kext`、`NMXAccel.kext`、`NMXAGDC.kext` **不可放进 OpenCore `EFI/OC/Kexts/`**，必须安装到 macOS 系统的 `/Library/Extensions/` 并重建 AuxKC（见下表）。

### B. 需放入总仓 `kexts-and-tools/` 的系统卷 / 用户态图形套件
| 源产物完整绝对路径 | 总仓目标路径 | 实机安装位置与说明 |
| --- | --- | --- |
| `/Users/yuanshuai/Desktop/intel-arc130v/out/IntelXeFB.kext` | `kexts-and-tools/IntelXeFB.kext` | 装至 `/Library/Extensions/IntelXeFB.kext` + 重建 AuxKC（OLED 2.8K 120Hz、4 向旋转、原生 `AppleBacklightDisplay`/`dsyp` 背光 + Type-C Pipe B `kMaxBProg=512` 高刷零拷贝翻页、双屏硬件光标与双屏 DC9 休眠） |
| `/Users/yuanshuai/Desktop/intel-arc130v/out/NMXAccel.kext` | `kexts-and-tools/NMXAccel.kext` | 装至 `/Library/Extensions/NMXAccel.kext`（IOAccelerator 桥接驱动，含多头 scanout 翻页与 `surfvram` 互斥保护） |
| `/Library/Extensions/NMXAGDC.kext` | `kexts-and-tools/NMXAGDC.kext` | 装至 `/Library/Extensions/NMXAGDC.kext`（AGDC 桥接驱动，来自 `install_lnl_ui.sh` 套件） |
| `/Users/yuanshuai/Desktop/intel-arc130v/out/NVMTLDriver` | `kexts-and-tools/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver` | 装至 `/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver`（含 12 槽 scanout、`g_ws_surf` 128 槽写追踪修复、`3d5bd1f` 动画优化与 `dcb1d2a` 闪屏修复，启用 `/Library/GPUBundles/NVMTLDriver.use-library`） |
| `/Library/GPUBundles/NVMTLDriverLib.bundle` | `kexts-and-tools/NVMTLDriverLib.bundle` | 完整 Metal 插件包参考（同步时注意排除内部 `*.bak.*` 备份文件，且替换 `NVMTLDriver` 为 `out/NVMTLDriver`） |
| `/Library/GPUBundles/nvmtl/libvulkan_intel.dylib` | `kexts-and-tools/nvmtl/libvulkan_intel.dylib` | 装至 `/Library/GPUBundles/nvmtl/`（Mesa ANV Xe2 Vulkan 驱动） |
| `/Library/GPUBundles/nvmtl/intel_icd.json` | `kexts-and-tools/nvmtl/intel_icd.json` | 装至 `/Library/GPUBundles/nvmtl/`（Vulkan ICD 配置） |
| `/Library/GPUBundles/nvmtl/libintelxeav1dec.dylib` | `kexts-and-tools/nvmtl/libintelxeav1dec.dylib` | 装至 `/Library/GPUBundles/nvmtl/`（VideoToolbox H.264/HEVC/AV1/VP9 硬解插件） |
| `/Library/GPUBundles/nvmtl/libintelxevenc.dylib` | `kexts-and-tools/nvmtl/libintelxevenc.dylib` | 装至 `/Library/GPUBundles/nvmtl/`（VideoToolbox H.264/HEVC/AV1 硬编插件） |
| `/Library/GPUBundles/nvmtl/libavcodec.63.dylib` | `kexts-and-tools/nvmtl/libavcodec.63.dylib` | 装至 `/Library/GPUBundles/nvmtl/`（编解码插件依赖库） |
| `/Library/GPUBundles/nvmtl/libavutil.61.dylib` | `kexts-and-tools/nvmtl/libavutil.61.dylib` | 装至 `/Library/GPUBundles/nvmtl/`（编解码插件依赖库） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/libmtl_preload.dylib` | `kexts-and-tools/libmtl_preload.dylib` | 可选：纯 CLI `ffmpeg` / VideoProc 预加载 Metal 用（`DYLD_INSERT_LIBRARIES`） |

### C. 需放入总仓 `scripts/` 的构建、安装与诊断脚本
| 源文件完整绝对路径 | 总仓目标路径 | 说明 |
| --- | --- | --- |
| `/Users/yuanshuai/Desktop/intel-arc130v/build_local.sh` | `scripts/arc130v/build_local.sh` | 本地一键跑 8 组宿主机单测 + `devices.py` + 编译全部 kext 与 `NVMTLDriver` |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/install_intelxe_oc.sh` | `scripts/arc130v/install_intelxe_oc.sh` | 安装 `IntelXe.kext` 到 `/Volumes/OC/EFI/OC/Kexts/` |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/rollback_intelxe_oc.sh` | `scripts/arc130v/rollback_intelxe_oc.sh` | 回滚 `/Volumes/OC/EFI/OC/Kexts/IntelXe.kext` |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/install_intelxefb.sh` | `scripts/arc130v/install_intelxefb.sh` | 安装 `IntelXeFB.kext` 到 `/Library/Extensions/` 并原子重建 AuxKC |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/rollback_intelxefb.sh` | `scripts/arc130v/rollback_intelxefb.sh` | 回滚 `/Library/Extensions/IntelXeFB.kext` 并重建 AuxKC |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/install_svpark_nvmtl.sh` | `scripts/arc130v/install_svpark_nvmtl.sh` | 原子替换 `/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver` 并重签 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/rollback_svpark_nvmtl.sh` | `scripts/arc130v/rollback_svpark_nvmtl.sh` | 回滚 `NVMTLDriver` |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/install_lnl_ui.sh` | `scripts/arc130v/install_lnl_ui.sh` | 首次全量安装 LNL 图形/视频用户态套件 + AuxKC |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/uninstall_lnl_ui.sh` | `scripts/arc130v/uninstall_lnl_ui.sh` | 卸载 LNL 图形用户态套件 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/one-key-hidpi.sh` | `scripts/arc130v/one-key-hidpi.sh` | IntelXeFB 通用一键多屏 HiDPI 脚本（与 `release/templates/hidpi.sh` 同步：自动适配 1080p/2K/4K/5K/16:10/21:9/3:2 解锁原生苹果 Retina 图标菜单、自动修复 HDMI-TV EDID、100% 兼容上游 `IntelXe Manager`） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/universal-hidpi.sh` | `scripts/arc130v/universal-hidpi.sh` | 跨平台通用一键 HiDPI 脚本（独立仓 `yuanshuai2017/universal-macos-hidpi` @ `1139ecb`；支持 WhateverGreen Intel/AMD、白苹果及 `IntelXeFB`，支持台式机/多屏按编号单选或多选、`--max-backing` 与 `--no-edid-patch`） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/hidpi_lnl.sh` | `scripts/arc130v/hidpi_lnl.sh` | （旧版）2880×1800 内屏专用 HiDPI 脚本（已被 `one-key-hidpi.sh` 统一替代） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/hidpi_external.sh` | `scripts/arc130v/hidpi_external.sh` | （旧版）外接屏专用 HiDPI 脚本（已被 `one-key-hidpi.sh` 统一替代） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/install_typec_fb.sh` | `scripts/arc130v/install_typec_fb.sh` | 一键备份并安装 Type-C 外接显示全套驱动（`IntelXeFB` + `NMXAccel` + `IntelXe` OC EFI + 12 槽 `NVMTLDriver` + 重建 AuxKC） |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/rollback_typec_fb.sh` | `scripts/arc130v/rollback_typec_fb.sh` | 一键回滚 Type-C 外接显示改动至 `*.bak.pre_typec` 备份 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/diag_pipeb_flip.sh` | `scripts/arc130v/diag_pipeb_flip.sh` | Pipe B 翻页、双头状态与寄存器只读诊断脚本 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/mtl_preload.m` | `scripts/arc130v/mtl_preload.m` | `libmtl_preload.dylib` 5 行源码 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/test_lnl_media.sh` | `scripts/arc130v/test_lnl_media.sh` | Media GT 20.00 / HuC / GSC / VCS0 硬解硬编验收脚本 |
| `/Users/yuanshuai/Desktop/intel-arc130v/scripts/test_ui_accel.sh` | `scripts/arc130v/test_ui_accel.sh` | Metal 桌面合成与渲染验收脚本 |

---

## 3. `EFI/OC/config.plist` 增量改动说明

> 以下仅列出与 **Intel Arc 130V GPU / 显示 / 混合核电源管理** 相关的增量改动（实机验证基线：`/Volumes/OC/EFI/OC/config.plist`）。

### 3.1 `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82`
1. **`boot-args`**（Type: `String`）—— 必须包含以下参数：
   ```text
   idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 -intelxefb_pipeb nmxheads=1
   ```
   - 调试期建议保留：`-v debug=0x100 keepsyms=1`
   - **严格禁止删除 `idlehalt=0`**（Lunar Lake 必需，否则随机卡死/异常）
   - `-intelxefb_pipeb nmxheads=1` 用于开启 Type-C 外接显示与双屏硬件加速
   - 完整实机值参考：`-v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -xcpm_ipi -s0ixwifipm -intelxefb_pipeb nmxheads=1`
2. **`csr-active-config`**（Type: `Data`）：
   - Hex：`03080000`（即 `0x0803`，允许未签名 AuxKC / `/Library/Extensions` 加载与调试）

### 3.2 `NVRAM -> Delete -> 7C436110-AB2A-4BBB-A880-FE41995C9F82`
- 确保包含（Type: `Array` of `String`）：
  - `boot-args`
  - `csr-active-config`

### 3.3 `Misc -> Security`
- `SecureBootModel`（Type: `String`）= `Disabled`（加载第三方 AuxKC `IntelXeFB.kext` / `NMXAccel.kext` / `NMXAGDC.kext` 必需）
- `DmgLoading`（Type: `String`）= `Signed`

### 3.4 `DeviceProperties -> Add`
- **无** `PciRoot(0x0)/Pci(0x2,0x0)` 核显伪装属性（**禁止**为 Arc 130V 注入旧代 `AAPL,ig-platform-id` / `device-id` 仿冒，全部交由 `IntelXe.kext` 原生匹配 `8086:64a0`）。

### 3.5 `Kernel -> Add`（新增/修改与加载顺序要求）
1. **禁用 `WhateverGreen.kext`**（`Enabled = false`，避免与 `IntelXe.kext` / `IntelXeFB.kext` 冲突）。
2. **新增 `HybridPM.kext`**（必须排在 `Lilu.kext` 之后；当前实机索引 `[3]`，`Lilu.kext` 为 `[0]`）：
   ```xml
   <dict>
     <key>Arch</key><string>Any</string>
     <key>BundlePath</key><string>HybridPM.kext</string>
     <key>Comment</key><string>HybridPM LNL 0xBD</string>
     <key>Enabled</key><true/>
     <key>ExecutablePath</key><string>Contents/MacOS/HybridPM</string>
     <key>MaxKernel</key><string></string>
     <key>MinKernel</key><string></string>
     <key>PlistPath</key><string>Contents/Info.plist</string>
   </dict>
   ```
3. **新增 `IntelXe.kext`**（纯 IOKit kext，不依赖 `Lilu`，放在基础驱动如 `VirtualSMC`/`USB` 之后即可；当前实机索引 `[20]`）：
   ```xml
   <dict>
     <key>Arch</key><string>Any</string>
     <key>BundlePath</key><string>IntelXe.kext</string>
     <key>Comment</key><string>IntelXe.kext LNL 8086:64a0 (-intelxe_allow_lnl)</string>
     <key>Enabled</key><true/>
     <key>ExecutablePath</key><string>Contents/MacOS/IntelXe</string>
     <key>MaxKernel</key><string></string>
     <key>MinKernel</key><string></string>
     <key>PlistPath</key><string>Contents/Info.plist</string>
   </dict>
   ```
4. **不要加入 `IntelXeFB.kext` / `NMXAccel.kext` / `NMXAGDC.kext` 到 `Kernel -> Add`**（它们由 `/Library/Extensions/` AuxKC 加载）。

### 3.6 `Kernel -> Quirks`（关键必选项确认）
- `AppleXcpmCfgLock` = `true`
- `DisableIoMapper` = `true`（禁用 VT-d DMAR，IntelXe DMA/GGTT 必需）
- `DisableLinkeditJettison` = `true`
- `LapicKernelPanic` = `true`
- `PowerTimeoutKernelPanic` = `true`
- `ProvideCurrentCpuInfo` = `true`（Lunar Lake 核心拓扑识别必需）

---

## 4. 文档与补丁路径

### 同步到总仓 `docs/` 的说明文档与技术报告
| 文件完整绝对路径 | 建议总仓目标路径 | 内容说明 |
| --- | --- | --- |
| `/Users/yuanshuai/Desktop/intel-arc130v/STATUS.md` | `docs/arc130v/STATUS.md` | 本汇总文件（以后每次新进展直接覆盖更新） |
| `/Users/yuanshuai/Desktop/intel-arc130v/docs/PLAN.md` | `docs/arc130v/PLAN.md` | 完整技术路线、硬件实测表、进度与待做清单（最新更新 2026-12-06） |
| `/Users/yuanshuai/Desktop/intel-arc130v/docs/HEADLESS_DEBUG_SETUP.md` | `docs/arc130v/HEADLESS_DEBUG_SETUP.md` | 无头/早期调试与日志采集配置说明 |
| `/Users/yuanshuai/Desktop/intel-arc130v/docs/handoffs/REPORT-lnl-gpu-freq-and-throttle.md` | `docs/arc130v/REPORT-lnl-gpu-freq-and-throttle.md` | LNL GPU 频率、功耗墙（PL1/PL4）与降频分析报告 |
| `/Users/yuanshuai/Desktop/intel-arc130v/docs/handoffs/HANDOFF-lnl-macos-next.md` | `docs/arc130v/HANDOFF-lnl-macos-next.md` | LNL macOS 阶段性交接文档 |
| `/Users/yuanshuai/Desktop/intel-arc130v/docs/handoffs/HANDOFF-lnl-perf-and-m4.md` | `docs/arc130v/HANDOFF-lnl-perf-and-m4.md` | 性能调优与 Flat-CCS（M4）实现记录 |

### 源码与补丁参考路径（按需查阅，不建议整仓拷贝进总仓）
- 驱动开发子仓（PR #17 基线 `origin/lnl-130v` @ `d2f86de`；Type-C 外接显示分支 `origin/lnl-130v-typec-display` @ `bafb99f`；4 向旋转与原生背光分支 `origin/lnl-130v-rotate-backlight` @ `d28bed6`）：`/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver`
- 通用 HiDPI 独立仓（`origin/main` @ `1139ecb`）：`/Users/yuanshuai/Desktop/intel-arc130v/universal-macos-hidpi`
- GitHub Actions CI 工作流：`/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver/.github/workflows/build-kext.yml`
- 本地 EFI 干净备份快照：`/Users/yuanshuai/Desktop/intel-arc130v/backups/oc-snapshot-20261207-2025_pre_typec/EFI`（另在 `/Volumes/OC/EFI-backup-pre-typec-20261207-2025.zip` 留存）
- 关键回滚备份目录：`/Users/yuanshuai/Desktop/intel-arc130v/backups`（含 `IntelXe.kext.bak.pre_typec`、`IntelXeFB.kext.bak.pre_typec`、`NMXAccel.kext.bak.pre_typec`、`NVMTLDriver.bak.pre_typec` 等）
