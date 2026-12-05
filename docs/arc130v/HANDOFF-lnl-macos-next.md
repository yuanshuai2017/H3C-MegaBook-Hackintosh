# Lunar Lake (Arc 130V) macOS 本地开发交接文档

> 生成时间：2026-12-03 21:45 | 用途：迁移到 macOS 上安装 Antigravity 后直接续接开发

---

## 1. 硬件与当前环境总览

- **机型**：H3C MegaBook 14
- **CPU**：Intel Core Ultra 5 228V（Lunar Lake `model 0xBD`，4P Lion Cove + 4 LP-E Skymont，32 GB LPDDR5X-8533）
- **核显**：Intel Arc 130V（PCI ID `8086:64a0`，Subsys `193d:5001`，Rev `0x04`，Xe2_LPG Graphics `20.04` / Media `20.00` / Display `20.00`）
- **内建屏**：14" EDO OLED `EE00QBA62.A`（`0x148f:0x1428`，eDP DSC `2880×1800 @ 120.00 / 60.00 Hz` LRR）
- **系统**：macOS 26.7.3 Tahoe（`Darwin 25.6.0`）
- **Git 仓库**：
  - Fork (`origin`)：`https://github.com/yuanshuai2017/intel-gpu-macos-driver.git`
  - 上游 (`upstream`)：`https://github.com/yusufklncc/intel-gpu-macos-driver.git`（基线 `0.1.7` = `990b650`）
  - 已推送分支：
    - **`lnl-130v`**（`e04d5eb`）：完整个人开发分支（含 `HybridPM` 诊断功能）
    - **`pr/hybridpm-lnl`**（`d8cea67`）：干净 PR #1 分支（仅 `HybridPM` `0xBD` 支持，1 commit，+42/-18）
    - **`pr/lnl-xe2-support`**（`fe21330`）：干净 PR #2 分支（Lunar Lake M2–M4 + 统一内存 `surfvram` + M4 Flat CCS + 接管式 eDP/HiDPI/Gamma + Metal 统一内存，12 commits，+1629/-334）
  - PR 文案模板：`/Volumes/Untitled/lnl_ui/PR-DRAFTS.md`（Windows 侧：`d:\intel-xe2-arc130V-hackintosh\docs\PR-DRAFTS.md`）

---

## 2. 已完成并真机验证的里程碑（全部 0 故障）

1. **M0–M3 基础与计算/Vulkan**：
   - 系统内存内核对象后端（CPU-WC 页表、LRC、集成 PTE 无 DM 位、GGTT `ggttMap`、LMEMBAR DSM 盗用内存管理）、`-intelxe_allow_lnl` 门控；
   - 32 项 Xe2 PAT（无 PTA）、WC/WB CPU 映射、LNL L3 调优、关闭 Wa_16023588340、`clbench` 1880 GFLOPS FP32、`mtl_tests bw` 峰值 128.8 GB/s。
2. **接管式 Display 20.00（M6）+ 统一内存 Metal 插件（M7）**：
   - 接管 BIOS GOP 帧缓冲、零拷贝系统内存硬件翻页、10-bit 硬件 Pipe Gamma、`Wa_22019338487` GSM 刷写、Xe2_LPD AUX EDID（`0x16fa10` + PICA 电源域）、内建 eDP + 60/120 Hz LRR + HiDPI；
   - `NVMTLDevice.m` / `nvmtl_vk.c` 集成显卡统一内存模式（`hasUnifiedMemory`、WB 一致性 Shared/Managed）。
3. **Stage 1：统一内存 `surfvram` 跨进程 IOSurface 零拷贝 + 硬件遥测**：
   - `IntelXe.kext` + `NVMTLDriver` 打通 `!hasVram` 跨进程 IOSurface 零拷贝（线性直拷 + BCS0 Tile4 `XY_BLOCK_COPY_BLT`）；`svimg` 8/8 字节级通过；
   - 新增只读 `GT0_PERF_LIMIT_REASONS (0x1381a8)` 和 `XE2_FLAT_CCS_BASE_RANGE (0x8800/0x8804)`（已证实 BIOS 开启 `XE2_FLAT_CCS_ENABLE=1`）。
4. **Stage 2（M4）：Lunar Lake 系统内存 Flat CCS 硬件无损压缩**：
   - `xe_flatccs.h`（188/188 主机单测通过）+ `xe_core.cpp`（BCS0 `XY_CTRL_SURF_COPY_BLT` + `MI_FLUSH_DW_CCS` 清零 WC `!noComp` BO、异步 `ccsTlbSeq`、`gMigPtLock` 并发保护、开机 PAT-12 压缩往返硬件自检 `err 0, badSrc 0, badDst 0 -> PASS`）；
   - 三档开关 `debug.intelxe.sys_flat_ccs`（`0` 关、`1` 内核就绪 [默认]、`2` 全桌面/App 热开）与启动关断开关 `-intelxe_nosysflatccs`；
   - `mtl_smoke`、`mtl_cube_read`、`mtl_tests` 在 `NVMTL_IGPU_CCS=1` 下全 0 错。
5. **HybridPM (`0xBD`)**：
   - P 核释放至 4.03 GHz，待机 IA 功耗仅 ~0.2 W。
6. **全量实测性能对比（`intelxe_surfvram=2 intelxe_sys_flat_ccs=2`，日志 `/Users/Shared/arc130v_logs/check_s2_desktop_20261203_124137.txt`）**：
   - 同口径 12 秒拖窗帧率：从 **`~46 FPS`**（551 flips）暴涨至 **`~111.4 FPS`**（1337 flips，逼近 120 Hz 满刷，**2.43× 提升**）；
   - M4 Flat CCS：`692` 次清零（`3.54 GB`，均耗时 `993 us`，`0` 失败），`691` 次压缩绑定（`0` 拒绝），`put tlb waits 0`；
   - `surfvram=2`：`adopted 244`，`imports 5132`（`same-handle 3458`），`copy failures 0`；
   - TLB 同步最大毛刺：从 **`244.6 ms`** 降至 **`1.41 ms`**（均值 `246 us`）；
   - 拖窗整包功耗 **`6.8–10.3 W`**（GT 仅 `0.7–1.6 W`），温度 **`47–49 °C`**；
   - 稳定性：**`0` CAT、`0` page fault、`0` GuC/GT reset、`0` TDR、`0` PT leak**。

---

## 3. 当前已部署的二进制与 EFI 状态

- **当前启动盘（内置 NVMe `G:\EFI` 与 U 盘 `E:\EFI` 已完全同步）**：
  - `IntelXe.kext`（sha256[:12] = `a2715be91aa5`，commit `3237059`）
  - `HybridPM.kext`（sha256[:12] = `86a002645f9b`，commit `3d352fe`，`pl1_mw=0` / `pl2_mw=0` 默认零干预）
  - `AirportItlwm-Tahoe-BE200.kext`（sha256[:12] = `06f86dbf73ed`，已启用，且 `SSDT-Disable_Network_RP02.aml` 已关闭，Wi-Fi 实测工作）
  - `HoRNDIS.kext`（sha256[:12] = `3aee462bce6d`，`iKeramat/HoRNDIS mac-15.5`，Android USB 共享网络已启用）
  - `config.plist`（sha256[:12] = `b47283560bb5`），`boot-args`：
    ```
    -v debug=0x100 keepsyms=1 revpatch=sbvmm idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2
    ```
- **macOS 系统内已安装**：
  - `/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver`（Stage 2 `E9EDF65EA7C2`，备份 `NVMTLDriver.bak.pre_s2` / `NVMTLDriver.bak.pre_s1`）
  - `/Library/GPUBundles/nvmtl/libvulkan_intel.dylib`（Mesa ANV，已验证支持 LNL `surfvram` 与 Flat CCS）
- **历史黄金基线备份**：
  - 原内置 NVMe 黄金 `G:\EFI` 已完整备份至 `d:\intel-xe2-arc130V-hackintosh\backups\efi-golden-897b4e883387\EFI`（`config.plist` sha256[:12] = `897b4e883387`）；U 盘 `E:\EFI` 同样保留作应急启动盘。

---

## 4. 重要排坑结论（不要重复踩坑！）

> **必读专报**：详细数据与寄存器对照见同目录 **`REPORT-lnl-gpu-freq-and-throttle.md`**。macOS 端 Antigravity **禁止再在 “GPU 卡 600 MHz / `0x11001100` / 解锁 12W 功耗墙” 上重复排查或编写超功耗代码！**

1. **不要再折腾“核显 600 MHz / `0x11001100` / `PL1=12W` 功耗锁死”**：
   - 已通过 Windows 11 原生 HWiNFO 证实：原生 Windows 11 下同样是 `PL1=12 W / PL2=25 W`、`IA: EDP/OTHER = 100%`、`GT: Max VR Voltage, ICCmax, PL4 = 100%`、`GT: Inefficient Operation = 100%`，桌面轻载核显只跑 `350–800 MHz`（均频 `413 MHz`）。
   - macOS 下拖窗 550–650 MHz 完全正常，真正卡顿原因已证实是未开 `surfvram=2` 和 Flat CCS（打开后在 550–650 MHz 下已达 111.4 FPS）。
2. **必须保留的稳定项与避坑项**：
   - **不要删 `idlehalt=0`**（LNL `X86_BUG_MONITOR` 防开机卡死必需，且待机 IA 功耗仅 0.2 W）；
   - **不要切 `NVMTL_DESC_MODEL=buffer`**（Xe2 上慢 3 倍，保持 `classic`）；
   - **不要开 `tlb_inring=1`**（无收益）；
   - **每次改动后必跑 `python3 tools/parity/devices.py`**（必须 `0 problem(s)`，绝不破坏 BMG 独显路径）；
   - 保持 `LapicKernelPanic=true`、`ResizeAppleGpuBars=-1`、`csr-active-config=03080000`、`SecureBootModel=Disabled`、`WhateverGreen.kext=Disabled`。

---

## 5. 在 macOS 上接手后的推荐工作流与下一步

### 5.1 本地自编译环境搭建（已打包好在 U 盘 `/Volumes/Untitled/lnl_dev/`，一条命令搞定！）
U 盘 `/Volumes/Untitled/lnl_dev/` 已备齐全部离线开发文件：
- `intel-gpu-macos-driver.bundle`（完整 Git 仓库含 `main` / `lnl-130v` / `pr/hybridpm-lnl` / `pr/lnl-xe2-support` 全部分支与提交历史）
- `lnl-deps.zip`（`external/MacKernelSDK`、`external/Lilu` [已解好 `hde32.h`/`hde64.h` 软链]、`firmware/`、`vk_headers/`）
- `docs/`（本交接文档、`PR-DRAFTS.md`、历史 `HANDOFF-lnl-perf-and-m4.md`）
- `setup_macos_dev.sh`（一键还原工作区并生成本地直编脚本 `build_local.sh`）

在 macOS 上安装 Xcode Command Line Tools（`xcode-select --install`）后，直接运行一行即可把全部源码和依赖复制到本地 `~/dev/intel-xe2-lnl`：
```bash
bash /Volumes/Untitled/lnl_dev/setup_macos_dev.sh
```
之后就能直接在 macOS 本地一键编译全部 kext、Metal 插件和主机单测（告别跨机传 zip）：
```bash
bash ~/dev/intel-xe2-lnl/build_local.sh
```

### 5.2 推荐后续优化路线（按日常笔记本收益排序）
- **P0-A：内屏 eDP 背光亮度调节（Display 20.00 `xe2lpd`）**
  - 先写只读探测读取 eDP AUX DPCD `0x700..0x72F`（OLED 面板通常走 **eDP AUX DPCD 亮度/Luminance 协议**，如 `EDP_BACKLIGHT_ADJUSTMENT_CAP` / `EDP_DISPLAY_CONTROL_REGISTER`）及 Xe2_LPD PWM 寄存器，确认这块 EDO OLED `EE00QBA62.A` 的真实调光方式后再接入 `IntelXeFB` 亮度接口。
- **P0-B：硬件鼠标光标（Cursor Plane）**
  - 在 `IntelXeFB` 为 LNL 系统内存启用 Display 20.00 硬件 Cursor Plane（消除鼠标移动触发全屏 WindowServer 合成，进一步降低轻载功耗并提升 120 Hz 跟手度）。
- **P1-A：M5 Media GT（GSC + HuC 二次认证 + VideoToolbox 硬件视频解码）**
  - 参照 `docs/design/DESIGN-lunar-lake.md` §5（`xe/lnl_gsc_1.bin`、`GSCCS0`、`4 MB` stolen BO、`NEW_HUC_AUTH`、Media SLPC 800 MHz 解封）。
- **P1-B：完整 Display 20.00 `xe2lpd`（外接 Type-C 显示器 + 原生 Modeset + DMC/DC 状态 + 睡眠唤醒）**
  - 睡眠唤醒需同步补全 M4 Flat CCS 休眠保存/恢复（Linux `xe_bo_evict.c` 思路：休眠时用 `XY_CTRL_SURF_COPY_BLT` indirect→direct 备份压缩 BO 的 CCS 元数据，唤醒后再恢复）。
- **P2：本机外设完善（独立于上游显卡 PR）**
  - 内置触控板多指/按键（`VoodooI2C` / HID 排查）、网卡/声卡细节。
