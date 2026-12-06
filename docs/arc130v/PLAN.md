# Intel Xe2 Arc 130V (Lunar Lake) macOS 驱动开发计划

> 生成日期：2026-12-02  
> 上游基础：基于 [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver) Fork（本地参考副本：`refs/intel-gpu-macos-driver`）  
> 核心架构参考：`refs/intel-gpu-macos-driver/docs/design/DESIGN-lunar-lake.md`、`docs/PROBE-MODE.md`

---

## 1. 本机硬件与环境基线（已实测确认）

- **机型 / BIOS**：H3C MegaBook 14（`SU V2.0`），BIOS `V500R001B01D019`
- **CPU**：Intel Core Ultra 5 228V（Lunar Lake，4P `APIC 0/8/16/24` + 4 LP-E `APIC 64/66/68/70`）
- **核显（目标设备）**：Intel Arc 130V（Xe2_LPG `20.04` / Media `20.00` / Display `20.00`）
  - PCI ID：`8086:64a0`（Subsystem `193d:5001`，Revision `0x04`）
  - PCI / ACPI 路径：`0:2:0` / `/_SB/PC00/GFX0@20000`
  - BAR0：`16 MB`（MMIO 0–4 MB + GSM 8–16 MB）
  - BAR2：`256 MB`（LMEMBAR：前 8 MB 为 GSM，之后为 Stolen DSM；**无独立 VRAM、不可 ReBAR**）
  - 当前显示：`IONDRVFramebuffer`（UEFI GOP 固件帧缓冲，`No Kext Loaded`）
- **无线 / 蓝牙**：Intel Wi-Fi 7 BE200（`8086:272B`，ACPI 路径 `/_SB/PC00/RP02/PXSX`，当前通过 `SSDT-Disable_Network_RP02.aml` 屏蔽，专注先修显卡）
- **键鼠 / 触控板**：
  - 磁吸键盘 + USB 精密触控板：`USB\VID_1C4F&PID_0086`（走 `XHCI Port 3`，触控板通过 `VoodooI2CHID.kext` 的 `VoodooI2CPrecisionTouchpadHIDEventDriver` + `VoodooInput.kext` 驱动）
  - 屏幕触屏 / 手写笔：`ACPI\GXTP738`（I2C HID）
- **系统与分区**：
  - macOS 26.7.3 Tahoe（`Darwin 25.6.0`），主机名 `arc130v`，用户 `yuanshuai`
  - 内置 NVMe（Disk 0）：`G:` = 内置黄金基线 `OC` 分区，`H:` = macOS APFS 系统盘（Windows 下通过 Paragon APFS 直接读写）
  - 桌面黄金备份：`C:\Users\25249\Desktop\【黄金基线备份】稳启8核EFI_20261202\EFI`
- **已验证 5/5 稳启的关键内核参数（绝不可删）**：
  - `Kernel -> Quirks -> LapicKernelPanic = true`
  - `boot-args` 必须保留：`idlehalt=0 tlbto_us=0`（解决 Lunar Lake 深度 C-State 睡死与跨核 TLB Flush IPI 超时冻死，且保持满血 8 核）
  - 专属 USB 定制：`UTBMap.kext`（`TXHC`: `SS01/SS02` Type C+Sw；`XHCI`: `HS01/HS02/SS01` Type C+Sw + `HS03-HS06` Internal）
- **自动离线日志采集（无需网络 / 黑屏必落盘）**：
  - 已安装 `LaunchDaemon`（`com.arc130v.autolog`，脚本位于 `G:\arc130v_setup\02_install_autolog.sh`）
  - 每次开机 20 秒后自动输出 `summary.txt`、`kernel_driver_log.txt`、`ioreg_gpu.txt`、`displays.txt` 及最近 3 份 `.panic` 至 macOS `/Users/Shared/arc130v_logs/boot_*`（Windows 下直接读取 `H:\Users\Shared\arc130v_logs\`）

---

## 2. 双 EFI 安全开发策略与 Baseline 改动清单

- **内置盘 `G:\EFI`**：保持为**只读黄金基线**，绝不轻易修改，随时可从 BIOS 启动项退回稳启状态。
- **测试 U 盘引导分区（`E:\EFI`，Disk 1 Fanxiang PS1008 FAT32 `OC`）**：已从 `G:\EFI` 完整同步并预先调好 `csr-active-config = 03080000`。所有显卡开发期改动（测试版 `IntelXe.kext`、`xeprobe` / `-intelxe_allow_lnl` 等）全部先改在 `E:\EFI` 上测试；每个阶段验证彻底稳定后，再同步回 `G:\EFI`。

### 测试 U 盘 EFI 相对黄金基线的修改对照

| 配置项 | 黄金基线（`G:\EFI`） | 测试 U 盘开发态 EFI | 注意事项 |
| --- | --- | --- | --- |
| `NVRAM -> csr-active-config` | `<03000000>` (`AwAAAA==`) | **`<03080000>` (`AwgAAA==`)** | 放宽 SIP，允许加载未签名开发版 kext 与用户态插件 |
| `NVRAM -> boot-args` | `-v debug=0x100 keepsyms=1 revpatch=sbvmm idlehalt=0 tlbto_us=0` | 按阶段切换：<br>• M0/M1：追加 **`xeprobe=0x64a0`**<br>• M2+：换成 **`-intelxe_allow_lnl`**<br>• M3/M7：追加 **`amfi_get_out_of_my_way=0x1`** | **不要加** B580 的 `intelxe_surfvram=2`；**务必保留** `idlehalt=0 tlbto_us=0` |
| `Kernel -> Add` | 19 个稳启 kext | • M0/M1 起添加自编 **`IntelXe.kext`**<br>• M2 正式匹配 `8086:64a0` 时**禁用 `WhateverGreen.kext`** | **不要加** `SSDT-ARCOFF.aml`（M6 前必须靠 UEFI GOP 亮屏） |
| `Booter -> ResizeAppleGpuBars` | `-1` | **保持 `-1`** | LNL 核显 BAR2 为固定 256 MB LMEMBAR，不可 ReBAR |
| `UEFI -> ReconnectGraphicsOnConnect` | `false` | **保持 `false`** | 已符合上游要求 |
| `Misc -> SecureBootModel` | `Disabled` | **保持 `Disabled`** | 已符合上游要求 |

---

## 3. 基于 `yusufklncc/intel-gpu-macos-driver` Fork 的分阶段路线图

按上游 `docs/design/DESIGN-lunar-lake.md` 里程碑推进，每个里程碑均有明确真机验收标准，且代码风格与架构对齐上游以便提交 PR。

### Phase 1（M0–M1）：Fork 建仓 + 真机跑通 `XeProbe`（Stage 1–5）
1. 在 GitHub Fork `yusufklncc/intel-gpu-macos-driver`，克隆至工作区并创建分支（如 `lnl-130v`）。
2. 在 macOS 下运行 `firmware/fetch.sh --probe lnl` 下载并校验 `xe/lnl_guc_70.bin`（GuC 70.72.1）。
3. 使用 `kernel/IntelXe/build.py` 编译携带 LNL GuC 探针固件的 `IntelXe.kext`。
4. 将 `IntelXe.kext` 放入测试 U 盘 `EFI/OC/Kexts` 并启用，在 U 盘 `config.plist` 的 `boot-args` 追加 `xeprobe=0x64a0`。
5. 从 U 盘引导进入 macOS，执行：
   ```sh
   sudo sysctl debug.xeprobe.run=5
   sh tools/report/collect-macos.sh --probe
   ```
6. **验收标准**：
   - Stage 1：准确读出 `GMD_ID 20.04 / Media 20.00 / Display 20.00`，正确解码 LMEMBAR Stolen 大小及引擎列表；
   - Stage 2：ForceWake 握手与释放无错误；
   - Stage 3–5：`lnl_guc_70.bin` 加载 READY，主 GT 引擎向系统内存写入测试值并回读校验通过。

### Phase 2（M2）：内核集成内存路径 & GuC 真正启动（~2000 行）
目标：在保留固件 GOP 显示的前提下，用 `-intelxe_allow_lnl` 让 `IntelXe.kext` 正式接管 `8086:64a0` 并稳定起 GuC。
1. **系统内存后端**（接入 `xe_memregion.h`）：
   - `ptPageAlloc`：页表改走系统内存页 + CPU-WC（或 clflush），所有 PTE/GGTT 清除 DM（Device Memory）位；
   - `lrcAlloc` / GuC UM queues：使用连续系统内存块；
   - GGTT：仅走 `ggttMap`，每 63 次写入加 `Wa_22019338487` flush；
   - Stolen 范围管理器：基于 `xeStolenDecodeIgfx`（BAR2 + 8 MB 起算 DSM）。
2. **LNL MMIO / 平台门控**：
   - 在热路径 MMIO 读中按平台启用 `Wa_15015404425`（读前向 `0x130030` 做 4 次 dummy write）；
   - 跳过 BMG 专属逻辑：`pcodeInitStatusLocked`、`assert_lmem_ready`、ReBAR 保存/恢复、独显温度传感器读取、`Wa_16023588340`（L2/CLOS3）；
   - 在 `build.py` 与 `xe_platform.cpp` 添加 `testerBootArg`（`-intelxe_allow_lnl`）及 `8086:64a0` 测试匹配项，测试 U 盘禁用 `WhateverGreen.kext`。
3. **验收标准**：`IntelXe.kext` 成功绑定 `8086:64a0`，GuC READY，`debug.intelxe.step` 通过，桌面正常显示且无黑屏/Panic。

### Phase 3（M3）：用户态 BO + Vulkan（Mesa ANV）离屏渲染与计算
1. `GEM_CREATE` / `xeClientMemory`：纯系统内存 BO，按 `cpu_caching` 区分 WB-coherent 与 WC 映射（`user/xemac` 补充系统 BO 的 WC 映射标记），跳过 VRAM 窗口/搬移/驱逐。
2. `migrateInit` 改为系统页窗口；补齐 LNL 32 项 PAT（关闭 PTA）、Compute MOCS（改 `uc_index`）及提交末尾 L3 flush tuning。
3. 补齐 LNL 专属 GuC KLV（`13011645652` 等）与 `xe_wa.c` / `xe_tuning.c` 差异表。
4. **验收标准**：`vulkaninfo` 正确识别 `INTEGRATED_GPU`（无 VRAM region），跑通 `tools/clbench` 与离屏 `vkcube`。

### Phase 4（M4 + M7）：系统内存 Flat CCS + 统一内存 Metal 插件
1. **Flat CCS（M4，~500 行）**：读取 `XE2_FLAT_CCS_ENABLE`，为可压缩系统 BO 追加 `size/512` CCS 页并由 migrate 引擎清零/维护。
2. **Metal 插件集成核显开关（M7，`nullmoth/plugin`，~300–500 行）**：
   - 测试 U 盘 `boot-args` 加入 `amfi_get_out_of_my_way=0x1`；
   - 按 `VkPhysicalDeviceProperties.deviceType == INTEGRATED` 旁路 VRAM 预算墙/驱逐路径，Shared/Managed 使用 `HOST_CACHED` 单副本，报告 `hasUnifiedMemory = YES`，跳过 `SURFACE_VRAM`。
3. **验收标准**：Metal 离屏测试与基础 Metal 应用运行通过，支持压缩 Render Target。

### Phase 5（M6 + M5）：显示引擎 `xe2lpd` + 媒体引擎 GSC/HuC
1. **低风险过渡显示（优先出桌面加速）**：先让 `IntelXeFB` 直接接管 BAR2 + 8 MB + offset 处的 Stolen GOP 固件帧缓冲（不做 modeset），跑通 **WindowServer Metal 硬件合成**。
2. **完整 Display 20.00 (`xe2lpd`)**：加载 `i915/xe2lpd_dmc.bin`，实现 C10 PHY eDP 内屏链路/电源时序/背光/PSR、LPDDR5X CDCLK/QGV 带宽表及 Type-C 外接输出。
3. **Media GT（M5）**：通过 GSCCS + 4 MB stolen BO 加载 `xe/lnl_gsc_1.bin`，完成 HuC 二次认证、解除 Media GT 800 MHz 频限（`Wa_22019338487`）、启用 Media C6 与 VideoToolbox 硬解硬编。

---

## 4. 新会话开发操作规范

1. **所有实验性 EFI 修改先改测试 U 盘**，确认可连续重启稳定后再同步至 `G:\EFI`。
2. **每次黑屏或崩溃后**，直接切回 Windows 检查 `H:\Users\Shared\arc130v_logs\boot_*` 与 `H:\Library\Logs\DiagnosticReports\*.panic`。
3. **参考代码分工**：主开发仓库为 `yusufklncc/intel-gpu-macos-driver` 的 Fork；本地 `refs/LunarBridge-Hackintosh` 仅作 Lunar Lake 寄存器/ForceWake/DMA 细节对照。

---

## 5. 当前进度与待做目标（更新：2026-12-06）

- **当前仓库基线**：`origin/lnl-130v`（`https://github.com/yuanshuai2017/intel-gpu-macos-driver`）
- **当前已稳启运行状态**：
  - `IntelXe.kext`（`5ca1c0c`）：Primary GT GuC 70.72.1 + `surfvram=2` + `sys_flat_ccs=2` + Media GT 20.00（VCS0 + HuC 9.4.13 + GSC cv104.1.0 + 1200 MHz 满频 + `vcs_flush_ccs=7`）
  - `IntelXeFB.kext`（`f5b36c0`）：2880×1800 @ 120/60 Hz OLED HiDPI、硬件光标、OLED `x^2.2` 感知背光曲线 + 冗余 AUX 跳过、10-bit Gamma、VRR/LRR、DPMS
  - `NVMTLDriver`：统一内存、Tile4 + `svpark` + 多级 mipmap `privpark`、`nvmtl_fo_partition` 轴对齐四边形快路径 + SSE2 超包围盒加速、Edge 158 沙盒修复、跨进程 `IOSurface` 同步围栏动态扩容
  - 本地备份快照：`/Users/yuanshuai/Desktop/intel-arc130v/backups/oc-snapshot-20261205/`

### 待做目标清单（最新状态）

| # | 任务 | 收益 | 工作量 | 风险 | 状态 | 备注 / 当前进展 |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Safari / WebKit 硬解开关 | B 站 / YouTube 等网页视频走 VCS0 硬解（H.264 / HEVC / AV1 / VP9），降 CPU 占用与发热 | 极小（几分钟） | 低 | ✅ 已完成 | `NVMTLDevice.m` 改用 `nvmtl_companion()` + SSV bundle 内置 `@loader_path` 解码库 + `intelxedec-webkit`；实测 Safari 4K H.264 直解 1147 帧 / 0 CPU copy / 0 errors，`VCS0` 中断 `3172` |
| 2 | 硬件视频编码验证（`libintelxevenc`） | 录屏、导出视频、投屏走 VCS0 硬件编码（H.264 / HEVC） | 极小（几分钟） | 低 | ✅ 已完成 | `vtencq` 实测 HEVC VBR 硬编 + HEVC 硬解 `60/60 ok`，解锁 1200 MHz 后达 `108.8 fps` |
| 3 | 休眠唤醒（Sleep / Wake）实测与修复 | 确认合盖睡眠 → 唤醒后桌面、OLED 亮度、硬光标、Flat-CCS、HuC/GSC/VCS0 硬解全部正常恢复 | 小–中 | 中 | ⬜ 待做 | 唤醒代码已预埋，但 Flat-CCS 休眠保存/恢复（M4）与 HuC/GSC 唤醒重载尚未实机验收 |
| 4 | LNL GSC + HuC 加载与认证 | 补齐 HEVC（H.265）硬解、解锁 Media GT 1200 MHz 满频、启用 Media C6 省电 | 中–大 | 中 | ✅ 核心已完成（`5ca1c0c`） | HuC 9.4.13 + GSC cv104.1.0 冷启动自加载、GSCCS0 + PXP 4.3 双重认证、HEVC 硬解/VBR 硬编与 1200 MHz 满频全部实测通过；仅剩 **Media C6 省电驻留** 归入 #7 省电项 |
| 5 | 共享 IOSurface Tile4 + Flat-CCS | 跨进程桌面合成开启压缩，进一步降低 2.8K 120Hz 内存带宽占用 | 中 | 中 | ✅ 已完成 | **无需重编 Mesa**（实测上游 0.1.7 ANV 原生支持 `I915_FORMAT_MOD_4_TILED_LNL_CCS`）；内核 `xe_flatccs.h` / `xe_core.cpp` / `IntelXe.cpp` + `nvmtl_vk.c` 实现沙盒安全 `OPT_IN_SV_CCS` / `QUERY_SV_CCS` 握手、PAT 12 绑定与 `XY_BLOCK_COPY_BLT` 透明 page-off/page-on；冷启全桌面 **77/77（100%）** 实时 Tile4 命中 `T4C`（含沙盒 Electron/Edge/Safari），6×4K 合成有效带宽 **`+28%–43%`**，像素 0 误差，`CAT/fault/ban/EBUSY = 0`（`flatccs_test` 491 项全过） |
| 6 | LNL 外接显示器（Type-C DP / HDMI） | 支持扩展屏 / 外接高刷显示器输出 | 很大（千行级） | 中–高 | ⬜ 待做 | 需实现 Xe2_LPD C10/C20 PHY、PICA/FIA、CDCLK 与完整 modeset |
| 7 | LNL DMC 固件 + DC 状态 / PSR / Media C6 省电 | 显著降低内屏亮屏待机功耗、提升电池续航 | 大 | 中–高 | ✅ 已完成 | 内嵌 `xe2lpd_dmc.bin v2.29`、关无用 `PW_2/PW_B/PW_C`（`0xfc0f -> 0x0c03`）、默认开启 DC6 + eDP PSR1 link-off + 空闲 VBLANK 动态屏蔽 + Media 20.00 `VCS0 PG (0x1a)`；1 小时实测静屏功耗从 `8.9–11.7 W` 降至 **`4.0 W`**（`GT 0.0 W`，`54 °C`，847 次 DC5/DC6 切换、0 报错） |
| 8 | Safari SSV 补丁（系统卷安装） | 打通 Safari `WebKit.GPU` Metal 网页渲染、WebGL/WebGPU 与 #1 视频硬解 | 极小 | 低 | ✅ 已完成 | 已封装一键脚本 `user/tools/install-safari-ssv.sh` 并集成进 CI `macOS-Runtime.zip`（含预改写 `@loader_path` 解码库与 `sigcheck`，目标机器零 CLT 依赖，一条命令 `--apply` + 重启即可） |
| 9 | 推送到 GitHub（`origin/lnl-130v`） | 同步所有已验证成果到远程仓库 | 极小 | 无 | ✅ 已完成 | `6ba08a3` + `4fed5ca` + `5ca1c0c` + `dcb1d2a` 已全部推送至 `origin/lnl-130v` |

### 原表外已顺手完成的稳定性修复
- ✅ **视频底部 Flat-CCS 花点根治 & Edge 158 沙盒修复**（`4fed5ca`）：`vcs_flush_ccs=7`、`SCRATCH3_LBCF=0x20000`、`XDG_RUNTIME_DIR` 兜底、`NVMTL_SURFIMP_SLOTS` `16 -> 48`，Edge B 站 4K60 AVC/AV1 实测丝滑无花点。
- ✅ **引导盘 `/Volumes/OC` 清理与本地备份**：清理 82 份旧日志、4 份旧 `.bak` kext 与 8 份旧 plist 备份，保留完整快照于 `backups/oc-snapshot-20261205/`。
- ✅ **Electron / Chromium 多窗口闪屏修复**（`dcb1d2a`）：`nvmtl_isync_list` 64 槽内联 + 动态扩容，解决切换前台窗口（Safari/QQ/Finder/网易云）时 Antigravity 左栏及 Electron 动效区闪屏。
- ✅ **OLED 背光 `x^2.2` 感知曲线与冗余 AUX 跳过**（`f5b36c0`）：纯整数 65 点 LUT（`debug.intelxefb_bl_gamma=1`），解决低亮度段第一格陡跳刺眼、高亮度段无感的问题，2082 项单测全过。
- ✅ **启动台与 Dock 动画流畅度优化**：`nvmtl_fo_partition` 轴对齐四边形快路径 + 16-tri SSE2 超包围盒（`quad128` 6.7× / `grid16x8` 10.1× / 神奇效果曲面网格 2.4× 提速），以及 `nvmtl_privpark` 支持 `1..16` 级 mipmap 私有渲染目标复用（消除 Tahoe 毛玻璃每帧 BO 分配/CCS 清零/VM 解绑与 TLB 刷新抖动）。
- ✅ **GitHub Actions CI 修复**：`build-kext.yml` 锁定 `LINUX_FIRMWARE_REF=20261019` 并补充拉取 `lnl_huc.bin` / `lnl_gsc_1.bin`、全套 9 组宿主机单测与 `IntelXeFB.kext` 构建验证。
