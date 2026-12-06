# H3C MegaBook 14（Lunar Lake Core Ultra 5 228V）S0 睡眠 / ACPI 模块状态

> **更新日期**：2026-12-06  
> **适用基线**：macOS 26.7.3 Tahoe（`Darwin 25.6.0` / `25G342`），OpenCore 1.0.8，SMBIOS `MacBookPro16,2`  
> **说明**：本文件供总仓 `H3C-MegaBook-Hackintosh` 读取汇总，本模块未直接修改或推送总仓，也未修改显卡驱动源码。

---

## 1. 本次改动与当前状态

### ✅ 已完成（阶段 0 + 阶段 1 全部跑通）
- **ACPI 深度分析**：解析本机 `FACP` / `LPIT` / `DSDT` / `SSDT11` / `SSDT14`，确认：
  - `FACP`：`LOW_POWER_S0_IDLE = 1`、`Control Method Power Button = 1`，`DSDT` 中 `Name (SS3, Zero)` 硬编码无 `_S3`；
  - `\_SB.PEPD`（`INT33A1` / `PNP0D80`）支持 Intel `_DSM`（`0x7F`，fn 5/6 调 `GUAM` + 写 `A_EC.MSFG` 通知 EC 进/出 Modern Standby）与 Microsoft `_DSM`（`0x181`，fn 7/8）；
  - `LPIT` 暴露 `0xFE00193C`（`PWRM+0x193C`，32-bit，`8197 Hz`）`SLP_S0` 驻留计数器；
  - 电源键 `\_SB.PWRB`（`PNP0C0C`，EC `_Q54`）与盒盖 `\_SB.PC00.LPCB.A_EC.LID0`（`PNP0C0D`，EC `_Q0C`/`_Q0D`）共用 EC GPE `0x6E`（110），原表均缺 `_PRW` / `PRW0`；
  - 核显 `GFX0`（`0:2:0`，`8086:64a0`）无 `_PR0`/`_PR3`/`_S0W`/`_DSW` 且 `_PS0`/`_PS3` 为空，叠加 `IntelXe` 未调 `enablePCIPowerManagement()`，在 Deep Idle 期间天然严格保持 PCI `D0`（绝不掉电进 D3cold）。
- **Tahoe 内核与 `idlehalt=0` 兼容验证**：
  - 反汇编本机 `/System/Library/Kernels/kernel` 与 `.kc` 证实：`idlehalt` 在 macOS 26.7.3 XNU/XCPM 中已不被解析，继续遵守红线保留 `idlehalt=0` + `tlbto_us=0` 与 S0 Deep Idle 零冲突；
  - 定位出当前 `Cpuid1Data = 0xA0655`（Comet Lake `0xA5`）在 `_xcpm_monitor_init` 中将 Deep Idle halt 封顶在 C6（`hint=0x20`），而 Ice Lake `0x706E5` 可解锁 C10（`hint=0x60`）；且 Tahoe 内核原生内置 `-xcpm_ipi` 可作为 Lunar Lake `X86_BUG_MONITOR` 的 IPI 唤醒兜底。
- **S0 Deep Idle 部署与实机联调闭环（联合显卡侧 `IntelXe` / `IntelXeFB`）**：
  - 实测 `IOPMDeepIdleSupported = Yes`，`PWRB` 已挂 `acpi-wake-gpe = 110` 与 `acpi-wake-s0-gpe = 110`；
  - `S0ixStandby.kext v0.6.22` 正常挂载 `PEPD`，自动修复 `AppleHPET` 4 个比较器阻塞（`timers 0xf`），将 9 个无驱动 PCI 设备置入 D3hot，对 LNL `0xBD` 核显零干预；
  - **已实机通过连续 3 轮 S0 Deep Idle 睡眠/唤醒**（最长单次 79 秒，`Last sleep type = 7`，`Last DSM entry/exit = Yes`，`EC wakes = 3`，`Dark Wake = 0`，`WakeTime ≈ 0.72 s`，按电源键一次唤醒）；唤醒后 120 Hz OLED / 背光 / 10-bit Gamma / DMC v2.29 + DC6 + PSR1 / Flat-CCS / Media GT 1080p 硬解、Wi-Fi、音频、USB 外设全部正常。

### ⚠️ 已知问题 / 当前限制
1. **当前阶段一仅达 `PC2: 99%`，`SLP_S0` 驻留仍为 `0 us`**：
   - `machdep.xcpm.deep_idle_last_stats` 实测：`CC7:0% C2:99% C3:0% C6:0% C7:0% C8:0% C9:0% C10:0%`；
   - 属阶段一预期现象：尚未切换 `Cpuid1Data`（仍为 Comet Lake `0xA0655`，XCPM 封顶 C6），且当前 3 轮测试均在插电 + 外接 USB 拓展坞下进行。
2. **`S0ixStandby` 尚未内置 Lunar Lake (`0xBD`) 的 C-state 与 PMC 位图**：
   - `C-state meter = No`、`SLP_S0 blocker report = unavailable`（不影响睡眠与 `LPIT` `SLP_S0` 计数读取；C-state 可通过 `sysctl machdep.xcpm.deep_idle_last_stats` 观测）。
3. **尚未完成纯电池合盖/开盖及长时续航实测**。

### ⏭️ 下一步
1. **阶段 2**：纯电池拔外设测试**合盖睡眠 → 开盖唤醒**（验证 `LID0` + `GFX0.GLID` 及充电态是否有 EC 反复 Dark Wake），并做 5–30 分钟睡眠基线功耗摸底。
2. **阶段 3（先二次备份当前已通版 EFI / 优先测试 U 盘灰度）**：将 `Cpuid1Data` 切为 Ice Lake `0x706E5`（`E5060700 00000000 00000000 00000000`，保留 `idlehalt=0 tlbto_us=0`，视需要加 `-xcpm_ipi`）解锁 MWAIT `0x60` / PC10，并按需叠加 `-s0ixhdapm`、`-s0ixl12 -s0ixclkpm`、`-s0ixwifipm` 排查 `SLP_S0` 阻塞源，将待机功耗压至 `< 0.5–0.8 W`。

---

## 2. 本次修改的 ACPI / Kext / `config.plist` 与 `pmset` 详情

> 黄金基线修改前已完整备份至：`/Volumes/OC/EFI-backup-golden-20261206-2144.zip`（45 MB）及 `/Users/yuanshuai/Desktop/sleep/backups/config.plist.golden-20261206-2144`。

### ACPI SSDT 新增（`/Volumes/OC/EFI/OC/ACPI/`）
| 文件 | 作用 | SHA-256（前 12 位） |
|---|---|---|
| `/Volumes/OC/EFI/OC/ACPI/SSDT-DEEPIDLE.aml` | 仅在 `_OSI("Darwin")` 下定义 `\_SB.LPS0` 与 `\_GPE.LXEN` 返回 `1`，开启 macOS 原生 Deep Idle | `543444c1c7ce` |
| `/Volumes/OC/EFI/OC/ACPI/SSDT-PWRB-PRW0.aml` | 为 `\_SB.PWRB` 注入 `_PRW`（Darwin 返回 `{0x6E, 0x03}`）与 `PRW0 ({0x6E, 0x03})`，在 Deep Idle 期间 arm EC GPE `0x6E` | `ba6803e53eba` |

### EFI Kext 新增（`/Volumes/OC/EFI/OC/Kexts/`）
| 文件 | 版本 / 来源 | 作用 | SHA-256（可执行文件前 12 位） |
|---|---|---|---|
| `/Volumes/OC/EFI/OC/Kexts/S0ixStandby.kext` | `v0.6.22` Release（`labrouss/S0ixStandby`，BSD-3-Clause） | 匹配 `PNP0D80`（`PEPD`），在 Deep Idle 睡眠/唤醒回调中调用 Intel/MS `_DSM`、修复 HPET 比较器阻塞、将无驱动 PCI 设备置入 D3hot、读取 `LPIT` `SLP_S0` 计数器 | `4eb2488e5ff0` |

### `/Volumes/OC/EFI/OC/config.plist` 关键改动（当前 SHA-256 前 12 位：`99e6eb573666`）
- **`ACPI -> Add`**：末尾追加并启用 `SSDT-DEEPIDLE.aml`、`SSDT-PWRB-PRW0.aml`（原 9 项不变）。
- **`Kernel -> Add`**：末尾追加并启用 `S0ixStandby.kext`（`Arch = x86_64`，`ExecutablePath = Contents/MacOS/S0ixStandby`，`PlistPath = Contents/Info.plist`；**不改动 Lilu / HybridPM / IntelXe 等既有顺序**）。
- **`NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> boot-args`**：保留原有全部参数（含 `idlehalt=0 tlbto_us=0` 与全部显卡参数），末尾仅追加 `-s0ixd3 -s0ixdbg`：
  ```text
  -v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -s0ixdbg
  ```
- **未改动项**：`ACPI -> Patch`、`Kernel -> Quirks`、`Kernel -> Emulate`（`Cpuid1Data` 仍为 `55060a00...`）、`DeviceProperties`、`Misc -> Boot -> HibernateMode`（原即为 `None`）均未做任何修改。

### macOS `pmset` 配置改动
已执行并生效：
```bash
sudo pmset -a hibernatemode 0 standby 0 powernap 0 tcpkeepalive 0
```
当前关键值：`hibernatemode 0`、`standby 0`、`powernap 0`、`tcpkeepalive 0`、`sleep 0`、`displaysleep 0`。

---

## 3. 需要同步进总仓 `H3C-MegaBook-Hackintosh` 的文件绝对路径

### 状态与说明文档
- `/Users/yuanshuai/Desktop/sleep/STATUS.md`

### ACPI 源码与编译产物（与当前 EFI 一致）
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.aml`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.aml`

### Kext 归档
- `/Users/yuanshuai/Desktop/sleep/kexts/S0ixStandby-0.6.22-Release.zip`
- `/Users/yuanshuai/Desktop/sleep/kexts/S0ixStandby.kext`

### S0ix 诊断与压测脚本（非 EFI 工具）
- `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-status.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-test.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/wake-report.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/sleep-power-test.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/sleep-loop.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/check-deepidle.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/lpm-status.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/pmc-dump.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/pmc-sleep-diff.sh`
- `/Users/yuanshuai/Desktop/sleep/tools/redact.sh`
