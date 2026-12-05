# Lunar Lake (Arc 130V) 性能与 M4 专项交接文档（统一交接）

> 生成时间：2026-12-03 | 当前代码基线：`lnl-130v` 分支 `fc22b0b`（已 push，工作区干净，`devices.py` = 0 problem）

---

## 1. 硬件与已验证里程碑

- **机器**：H3C MegaBook 14，Intel Core Ultra 5 228V（Lunar Lake `model 0xBD`，4P Lion Cove + 4 LP-E Skymont，32 GB LPDDR5X）
- **核显**：Intel Arc 130V（`8086:64a0`，Subsystem `193d:5001`，Rev `0x04`，Xe2_LPG Graphics `20.04` / Media `20.00` / Display `20.00`）
- **内建屏**：14" EDO OLED `EE00QBA62.A`（`0x148f:0x1428`，eDP DSC `2880×1800 @ 120.00 / 60.00 Hz` LRR）
- **系统**：macOS 26.7.3 Tahoe（`Darwin 25.6.0`）
- **代码仓库**：`d:\intel-xe2-arc130V-hackintosh\intel-gpu-macos-driver`（分支 `lnl-130v`，HEAD `fc22b0b`）
- **已验证通过**：
  - M0–M3 + Vulkan ANV（1880 GFLOPS FP32）全通；
  - 16 GB 统一显存报告、零拷贝系统内存硬件翻页（`nmxaccel_flips=4944`、`scanout_copies=0`、`flip_refused=0`）、10-bit 硬件 Pipe Gamma（`gamma_loads=126`）；
  - 内建 `Color LCD` + HiDPI Retina（`1440×900` / `1680×1050` / `1920×1200` 等 76 个模式，`120/60 Hz` 全通，Pipe A vblank 实测精确 120.0 Hz）；
  - `HybridPM.kext`（`fc22b0b`）已加入 Lunar Lake `0xBD` 支持（`pScale=86957`, `eScale=0`, `_rdmsr_carefully`）并在 `E:\EFI` 上验证生效：`route=1, enabled=1`，P 核从 `1.53 GHz` 释放到 `2.5–4.03 GHz`，`1440×900` 拖窗口从 `36–40 FPS` 提升到 **`61 FPS`**；
  - 稳定性：0 CAT error、0 TDR、0 GuC/GT reset、0 page fault；`mtl_props`、`mtl_smoke`、`mtl_cube_read` 均 0 错。

---

## 2. 安全红线与工作流约定（必须严格遵守！）

1. **双 EFI 严格隔离**：
   - **`G:\EFI`（内置 NVMe）：只读黄金基线，严禁任何修改！**（`config.plist` sha256 前 12 位：`897b4e883387`）。
   - **所有 EFI / kext / boot-args 修改只能改 U 盘 `E:\EFI`**，修改 `E:\EFI\OC\config.plist` 前必须先做备份。
2. **`E:\EFI\OC\config.plist` 稳定红线**：
   - `boot-args` 必须保留：`idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1`（`idlehalt=0` 是 LNL `X86_BUG_MONITOR` 防开机卡死必需，且 `hpmstat` 已证实待机 IA 功耗仅 `0.2 W`，不要删！）；
   - 保持 `LapicKernelPanic=true`、`ResizeAppleGpuBars=-1`、`csr-active-config=03080000`、`SecureBootModel=Disabled`、`WhateverGreen.kext=Disabled`、`HybridPM.kext` 紧跟在 `Lilu.kext` 后；
   - **不要**盲目把 `intelxe_surfvram=2` 写死进 `boot-args`，必须先通过运行期 `sudo sysctl -w debug.intelxe.surfvram=1` / `2` 灰度验证稳定。
3. **卷与编译流程**：
   - `H:\` 是 Paragon APFS（Windows 下**只读**，日志在 `H:\Users\Shared\arc130v_logs\`）；
   - `I:\` 是 U 盘 exFAT（macOS 挂载为 `/Volumes/Untitled`），所有 macOS 脚本/工具放 `I:\lnl_ui\`，**所有 `.sh` 脚本必须 LF 换行（无 `\r`）**；
   - 改代码后必跑 `python tools/parity/devices.py`（必须 `0 problem(s)`，绝不破坏 BMG），提交推送：`git -c http.proxy= -c https.proxy= push origin lnl-130v`；
   - 打包离线编译 zip 到 `d:\intel-xe2-arc130V-hackintosh\`，用户在 MacBook Pro 上 `sh build_here.sh` 编译后把 `*-OUTPUT.zip` 放桌面 `C:\Users\25249\Desktop\`，归档到 `d:\intel-xe2-arc130V-hackintosh\builds\<tag>\` 后再部署到 `E:\EFI` / `I:\lnl_ui\`。
4. **已验证要避开的坑**：
   - **不要**切 `NVMTL_DESC_MODEL=buffer`（`docs/design/DESIGN-anv-descbuf-cost.md` 已证实在 Xe2 上慢 3 倍，保持 `classic`）；
   - **不要**折腾 `tlb_inring=1`（`docs/design/DESIGN-rb8-cost.md` 已证实无收益）；
   - **不要**删 `idlehalt=0`（`hpmstat` 已证实清白，删了会开机卡死）；
   - 外接拓展坞 + 鼠标下拖窗口和 Safari 滚动仍然偏卡（不是触控板回报率问题；内置触控板多指/按键问题以后再修）。

---

## 3. 已测性能摸底数据（关键日志都在 `I:\lnl_ui\`）

- 无 HybridPM：`I:\lnl_ui\perf_diag_20261203_071028.txt`、`071101.txt`、`071254.txt`
- 有 HybridPM：`I:\lnl_ui\test_hybridpm_20261203_075620.txt`、`075741.txt`
- 内核统计：`H:\Users\Shared\arc130v_logs\boot_20261203_064635\summary.txt`
- **关键实测事实**：
  1. `WindowServer` 帧率与 CPU 频率几乎严格线性（`~24.5 FPS / GHz`）：`1.53 GHz → 36–40 FPS`、`2.0 GHz (epp=128) → 51 FPS`、`2.53 GHz (epp=0) → 61 FPS`（且 E 核 4/5 分担了 35%–43% 负载）；
  2. 5 分钟内内核出现 **`TLB round trips 3885 (max 244.6 ms)`**、**`unbinds 3806`**、**`deferred frees 8949`**；
  3. 核显在 `req <= 950 MHz` 时 `act` 1:1 精准跟随（`req 933 → act 950`），但 **`req = 1850 MHz` 时 `act` 反而死锁在 `600–950 MHz`**（即使插电、`55 °C`、`pkg 9–10 W`、`GT 1.2 W`）；
  4. `hpmstat`：`MSR PL1 12.0 W, PL2 25.0 W`（**未锁**，无 `, locked`）、`MCHBAR PL1 0.0 W (off)`、`limits now: OTHER` 常亮；对比 Windows 11 下跑着 `dptftcs` + `ipfsvc`（Intel DTT/IPF），轻载桌面 `PKG 6.6–7.6 W (IA 2.0–2.6 W, GT 0.05–0.17 W)`。

---

## 4. 按优先级顺序推进的三阶段路线

### 阶段 1（最高优先，专治 Safari 卡顿 + TLB 毛刺，同时为阶段 2/3 采硬件寄存器）
**目标**：打通 Lunar Lake 统一内存 `surfvram` 跨进程 IOSurface 零拷贝 + 读出 `0x1381a8` & `XE2_FLAT_CCS_ENABLE`
1. **统一内存 `surfvram`**：
   - 先读 `docs/design/DESIGN-iosurface-vram.md`，重点审计：
     - `nullmoth/plugin/nvmtl_vk.c:2731`（目前硬编码 `if (!g_dev || g_integrated) return 0;` 禁用了跨进程共享 BO）；
     - `kernel/IntelXe/xe_core.cpp:9485-9560`（`xeSurfAdopt` 目前只走 `vramAllocBo`，需支持 `!isDgfx` 分配清零后的系统内存 BO；`svCopyBo` 需审计 LNL 无 VRAM identity map 时系统 BO ↔ IOSurface pages 的 copy-engine 双窗口拷贝）；
     - `NMXAccel`（`nmxSurfDirty` / `NVResource::pageoff` 对 `!isDgfx` 的兼容性）；
     - Mesa ANV 现有 `libvulkan_intel.dylib` 里的 `nvmtl_anv_surface_vram_import_v1` 是否兼容导入 LNL 系统 BO（避免盲目假定无需改 Mesa）。
   - 用运行期 `sudo sysctl -w debug.intelxe.surfvram=1` / `2` 灰度测试，验收：`adopts > 0`、`imports > 0`、`copy failures 0`、Safari 滚动顺滑度提升且 `TLB round trips` / `unbinds` 暴降。
2. **顺手在 `IntelXe.kext` 加上两个硬件寄存器读取**（`debug.intelxe.dump` / `sensors`，注意 forcewake 安全）：
   - **`GT_PERF_LIMIT_REASONS (0x1381a8)`**（原值 + 位解码）→ 为阶段 3 一锤定音查明核显为什么锁 600 MHz；
   - **`XE2_FLAT_CCS_BASE_RANGE_LOWER` (`XE2_FLAT_CCS_ENABLE` bit 0)** → 为阶段 2 确认 H3C BIOS 是否已开 Flat CCS。

### 阶段 2（M4：Lunar Lake 系统内存 Flat CCS 硬件无损压缩）
**目标**：给 2.8K/3.3K 渲染目标和 macOS Tahoe 液态玻璃减负 40%–60% 内存带宽
1. 对照 `docs/design/DESIGN-lunar-lake.md`（Section 2 & 3）与 Linux mainline `drivers/gpu/drm/xe/`（`xe_device.c`、`xe_bo.c`、`xe_migrate.c`、`xe_pat.c`、`xe_vm.c`）：
   - 探测 `XE2_FLAT_CCS_ENABLE`（BIOS 关闭时自动安全降级）；
   - 在 `DRM_IOCTL_XE_GEM_CREATE`（`xe_core.cpp:10849-10890`）系统 BO 分支正确记录 `bo->noComp` / `bo->scanout`，在 `VM_BIND`（`xe_core.cpp:7598-7612`）放开 LNL 系统 BO 的 `compBound` 与压缩 PAT 校验（仅 WC 系统 BO 允许压缩 PAT）；
   - 对新创建的 WC + `!noComp` 系统 BO 用 Copy Engine 清零 Flat CCS 元数据并接入 `bo->clear` 依赖（严格核对 Linux `xe_migrate.c` Xe2 指令编码，不对 WB BO 做多余清零），预留关闭开关；
   - 确保 scanout 线性翻页缓冲与 `surfvram` 共享表面不读到未解压字节。
2. 先用环境变量 `NVMTL_IGPU_CCS=1` 逐项测 `mtl_smoke` / `mtl_cube_read`（0 错像素）/ Safari / 桌面无花屏，再决定在 `nullmoth/plugin/nvmtl_vk.c:179` 对 LNL 默认开启。

### 阶段 3（彻底解开核显 `600 MHz` 锁频 + Lunar Lake `PL1=12W` / EC 功耗墙优化）
**目标**：把 Arc 130V 持续频率从 `600 MHz` 解放到接近 `1850 MHz`，P 核稳定在 `3.2–4.2 GHz`
1. 根据阶段 1 拿到的 **`GT_PERF_LIMIT_REASONS (0x1381a8)`** + 跑一次**纯 GPU 满载测试**（如 `vkcube` / `clbench`），先 100% 区分是硬件功耗墙限频还是 SLPC 参数问题（对照 Linux `xe_guc_pc.c`）；
2. 查清 Lunar Lake（`0xBD`）的真实 `PL1` 限频路径（`MSR 0x610` 12.0 W 未锁 + `MCHBAR` / TPMI / PCI `00:04.0`），并核实 H3C BIOS 性能模式选项；
3. 如证实 `MSR 0x610` 的 12 W 就是瓶颈，可在 `HybridPM.cpp` 加入**纯可选、带安全硬上限（<= 28W，默认 0 不改动，保留温控）的 `debug.hybridpm.pl1_mw` sysctl** 灰度实测帧率、温度与频率收益；视情况评估 macOS 大小核调度优化（`E 核 4/5` 吃满问题）。

---

## 5. 长期未做项（本阶段暂不碰，留待后续）
- M5 Media GT（GSC + HuC 二次认证 + VideoToolbox 硬件视频解码）
- 硬件鼠标指针、睡眠唤醒与背光控制、内置触控板多指/按键修复
