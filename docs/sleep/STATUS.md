# H3C MegaBook 14（Lunar Lake Core Ultra 5 228V）S0 睡眠 / ACPI 模块状态

> **更新日期**：2026-12-07  
> **适用基线**：macOS 26.7.3 Tahoe（`Darwin 25.6.0` / `25G342`），OpenCore 1.0.8，SMBIOS `MacBookPro16,2`  
> **当前里程碑**：**硬件 `SLP_S0` + `S0i2.1` 全链路打通（`CC7: 99%` / `PC10: 99%` / `SLP_S0: 99.6%` / `S0i2.1: 99.5%`，11.2 分钟纯电池合盖零早醒，纯睡眠功耗从 `~3.8–3.9 W` 降至 `~1.6–1.8 W`）**  
> **说明**：本文件供总仓 `H3C-MegaBook-Hackintosh` 读取汇总，本模块未直接修改或推送总仓，也未修改显卡驱动源码。

---

## 1. 阶段进度与实机验证总览

### ✅ 已完成（阶段 0 → 阶段 3.3 全部实机跑通）

1. **阶段 0 — ACPI 深度分析与 Tahoe 内核核查**
   - 解析本机 `FACP` / `LPIT` / `DSDT` / `SSDT11` / `SSDT14`：
     - `FACP`：`LOW_POWER_S0_IDLE = 1`、`Control Method Power Button = 1`，`DSDT` 硬编码 `Name (SS3, Zero)` 无 `_S3`；
     - `\_SB.PEPD`（`INT33A1` / `PNP0D80`）支持 Intel `_DSM`（`0x7F`，fn 5/6 调 `GUAM` + 写 `A_EC.MSFG` 通知 EC 进/出 Modern Standby）与 Microsoft `_DSM`（`0x181`，fn 7/8）；
     - `LPIT` 暴露 `0xFE00193C`（`PWRM+0x193C`，32-bit，`8197 Hz`）`SLP_S0` 驻留计数器；
     - `\_SB.PWRB`（`PNP0C0C`，EC `_Q54`）与 `\_SB.PC00.LPCB.A_EC.LID0`（`PNP0C0D`，EC `_Q0C`/`_Q0D`）共用 EC GPE `0x6E`（110），原表均缺 `_PRW` / `PRW0`；
     - 核显 `GFX0`（`0:2:0`，`8086:64a0`）无 `_PR0`/`_PR3`/`_S0W`/`_DSW` 且 `_PS0`/`_PS3` 为空，叠加 `IntelXe` 未调 `enablePCIPowerManagement()`，Deep Idle 期间保持 PCI `D0`（绝不掉电进 D3cold）。
   - 反汇编本机 `/System/Library/Kernels/kernel` 与 `.kc`：
     - `idlehalt` 在 macOS 26.7.3 XNU/XCPM 中已不被解析，继续保留红线 `idlehalt=0` + `tlbto_us=0` 与 Deep Idle 零冲突；
     - `Cpuid1Data = 0xA0655`（Comet Lake）将 Deep Idle halt 封顶在 C6，切换至 Ice Lake `0x706E5` 可解锁 C10（`hint=0x60`）；
     - Tahoe 内核原生支持 `-xcpm_ipi`（以 IPI 替代 MONITOR 写唤醒，等价 Linux `X86_BUG_MONITOR` 修复）。

2. **阶段 1 & 2 — S0 Deep Idle 与纯电池合盖睡眠闭环**
   - 部署 `SSDT-DEEPIDLE.aml`、`SSDT-PWRB-PRW0.aml`、`S0ixStandby.kext v0.6.22`，联合显卡侧 S0 补丁完成 3 轮 `pmset sleepnow` → `PWRB` 唤醒（`SleepType 7`，`Last DSM entry/exit = Yes`，`WakeTime ≈ 0.72 s`）以及纯电池合盖睡眠 → 开盖唤醒（`PWRB XHCI/Lid Open`）。

3. **阶段 3.1 & 3.2 — 解锁 `CC7 99%` + `PC10 99%` + PMC 4KB 寄存器定位 `SLP_S0` 唯一卡点**
   - `Cpuid1Data` 切至 Ice Lake `0x706E5`（`e5060700...`）+ 加 `-xcpm_ipi` 解锁 `CC7: 99%`（并解决无 `-xcpm_ipi` 时的秒醒与高负载）；
   - 通过 `-s0ixpcidump` 定位 BE200 Wi-Fi（`55:00.0 8086:272b`）睡眠态卡 `D0`，加 `-s0ixwifipm` 后 BE200 正确进 `D3 + PCI-PM L1.2`（唤醒后 Wi-Fi/音频均正常），解锁 **`C10 (PC10): 99%`**；
   - 9.5 分钟纯电池基线功耗测得 **`~3.8–3.9 W`**（`4.75 W raw`，`SLP_S0 = 0 us`）；
   - 通过 `-s0ixpmcdump` 抓取 4KB Lunar Lake PMC 寄存器并对照 Linux `intel_pmc_core/lnl.c` 解码：确认所有平台/外设 IP（XHCI/TBT/NVMe L1.2/BE200 L1.2/ACE 音频/NPU/ISH/I2C/MEI）全 `D3`、0 LTR 阻塞，精确定位唯一阻止 `SLP_S0` 的硬件位为 eDP 显示链路（`D2D_DISP_PGD1_PG_STS` + `D2D_NOC_DISP_EDP_QACTIVE_REQ_STS_31`）。

4. **阶段 3.3 — 联合显卡侧 PSR1 Link-Off + DC6 打通真硬件 `SLP_S0` (`S0i2.1`)**
   - 显卡侧启用低风险方案（`IntelXeFB` 睡眠期间保持 eDP PSR1 Link-Off + DC6，`debug.intelxefb_psr_sleep=1`，不碰 eDP DSC modeset，`GFX0` 仍保持 PCI D0）后，两个 eDP 阻塞位立即翻转为 **`1`**，联动位 `DISP_PGA_PGD0`、`DISP_PSF_PGD0`、`D2D_NOC_PGD2`、`VNN_SOC_REQ` 全部通过。
   - **11.2 分钟纯电池合盖实测**（[lid-power-20261207-110952.log](file:///Users/yuanshuai/Desktop/sleep/logs/lid-power-20261207-110952.log)）：
     - 睡眠时长：**`672 s`（11.2 min）**，全程合盖零早醒，开盖 `PWRB/Lid Open` 正常唤醒（`WakeTime ≈ 0.70 s`）；
     - `machdep.xcpm.deep_idle_last_stats`：**`0:11:09 CC7:99% C2:0% ... C10:99%`**；
     - `SLP_S0` (`0x193C`)：**`+5,484,230 ticks = 669.05 s`**（`@ 8,197 Hz`，**`99.6%`**）；
     - `LPM_RES[1]`（**`S0i2.1`**, `0x17A4`）：**`+21,917,295 ticks = 668.86 s`**（`@ 32,768 Hz`，**`99.5%`**）；
     - 电池消耗：窗口总耗 `55 mAh / 0.471 Wh`（`2.39 W raw`，含前后共 37 s 约 `15–16 W` 醒态开销 `≈ 0.15 Wh`）；扣除醒态后 **纯 `S0i2.1` 睡眠功耗约 `~1.6–1.8 W`**（较 `SLP_S0=0` 时的 `~3.8–3.9 W` 下降 **`~2.1 W`**，已砍半；醒后电池电压回弹 `+143 mV`）；
     - 唤醒后显示 / 背光 / DMC / PSR1 / Flat-CCS / Wi-Fi / 音频全正常，CAT/TDR/ban = 0。

---

### ✅ 联合闭环定论（阶段 3.4 — `S0i2.2` 唯一根因已 100% 锁定）
- 显卡侧通过 4 项独立变量实测完成排障闭环：
  1. **GT0 RC6 = 100%**；
  2. **Media MC6 = 100%**；
  3. **`GFX0` PCI D3hot (`NoSoftRst=1`) 无损进出验证**；
  4. **冷开机 `-intelxe_nogsc` 彻底排除 GSC**。
- **工程定论**：
  - 在当前 **adopt-only（PSR1 Link-Off + DC6，不断 eDP DSC 链路）** 架构下，硬件物理上限即 **`S0i2.1`**（实测 `99.5%–99.9%+` 驻留、纯睡眠功耗 `~1.6–1.8 W`、`~0.55–0.70 s` 秒醒、零 modeset 黑屏风险）；
  - 平台/外设侧已 100% 清零无任何阻塞；PMC 中唯一阻止 `S0i2.2`（`LPM_RES[2]`）的 `Map[12] b8` **`D2D_NOC_CFI_QACTIVE_REQ_STS = 0`**（连带阻挡 `SAF_PLL_OFF`、`FABRIC_PLL_OFF`、`SOC_PLL_OFF`、`XTAL_AGGR_OFF`）已 **100% 唯一收敛到 Display Engine 停留在 DC6 而非 DC9**（Transcoder A / C10 PHY / CDCLK / OLED VDD 保持供电）。
  - 若要进一步冲击 `S0i2.2`（`< 0.8 W`），需在显卡侧单独立项 **Phase 4**（Xe2_LPD Display 20.00 完整 eDP C10 PHY + DSC 1.2 + Panel VDD `PP_CONTROL` + CDCLK 关断进 DC9 及唤醒全链路 modeset 恢复）。

---

### ⚠️ 已知问题 / 待收尾项
1. **`S0i2.2`（`< 0.8 W`）归属显卡侧 Phase 4（DC9 全链路关断与恢复）**：平台 / ACPI / OpenCore / `S0ixStandby` 侧已无任何剩余阻塞项。
2. **偶发电池态 `GPE 0x6e (EC)` 早醒（历史出现过 1 次）**：
   - 最新 11.2 分钟纯电池合盖未复现；后续可做 30–60 分钟长时合盖、插电合盖（确认 AC 态无 EC/RTC 频繁早醒）及 `sleep-loop.sh` 连续压测确认长期稳定性。
3. **调试 boot-args 视是否立即启动 Phase 4 决定去留**：
   - 当前保留 `-s0ixdbg -s0ixpcidump -s0ixpmcdump`；若进入日常稳定态可精简为功能必需的 `-s0ixd3 -xcpm_ipi -s0ixwifipm`。
4. **合盖开盖极短暂 1 帧花屏闪现**（瞬间恢复）：归属显卡侧唤醒时序微调。

---

### ⏭️ 下一步
1. **二选一**：
   - **进入日常定稿**：从 `boot-args` 清理 `-s0ixdbg -s0ixpcidump -s0ixpmcdump`（仅保留 `-s0ixd3 -xcpm_ipi -s0ixwifipm`），做一次插电合盖 + 长时稳定性回归，并归档正式版 EFI；
   - **继续立项 Phase 4（DC9 → `S0i2.2`）**：保留 `-s0ixpmcdump` 便于显卡侧打通 DC9 后第一时间核验 `D2D_NOC_CFI_QACTIVE_REQ_STS = 1` 与 `LPM_RES[2]` (`S0i2.2`) 驻留。

---

## 2. EFI 备份与当前改动详情

### EFI 里程碑备份（均已 `unzip -tq` 校验通过）
| 阶段 | EFI 完整备份 | `config.plist` 备份 | 说明 |
|---|---|---|---|
| 原始黄金基线 | `/Volumes/OC/EFI-backup-golden-20261206-2144.zip` (45 MB) | `/Users/yuanshuai/Desktop/sleep/backups/config.plist.golden-20261206-2144` | 接入 S0 前原始状态 |
| 阶段 1+2 基线 | `/Volumes/OC/EFI-backup-s0-stage12-20261207-0000.zip` (63 MB) | `/Users/yuanshuai/Desktop/sleep/backups/config.plist.s0-stage12-20261207-0000` | Comet Lake `0xA0655`，S0 + 合盖首通 |
| 阶段 3.3 `S0i2.1` 基线 | `/Volumes/OC/EFI-backup-s0i21-20261207-1126.zip` (63 MB) | `/Users/yuanshuai/Desktop/sleep/backups/config.plist.s0i21-20261207-1126` | Ice Lake `0x706E5` + `PC10 99%` + `S0i2.1 99.5%` |
| **Phase 4 前最新 `S0i2.1` 快照** | **`/Volumes/OC/EFI-backup-s0i21-pre-phase4-20261207-1234.zip` (63 MB)** | **`/Users/yuanshuai/Desktop/sleep/backups/config.plist.s0i21-pre-phase4-20261207-1234`** | **含 11:32 更新的 `IntelXe.kext` + 保留 `-s0ixpmcdump`，供 DC9 冲刺随时回滚** |

### ACPI SSDT 新增（`/Volumes/OC/EFI/OC/ACPI/`）
| 文件 | 作用 | SHA-256（前 12 位） |
|---|---|---|
| `/Volumes/OC/EFI/OC/ACPI/SSDT-DEEPIDLE.aml` | 仅在 `_OSI("Darwin")` 下定义 `\_SB.LPS0` 与 `\_GPE.LXEN` 返回 `1`，开启 macOS 原生 Deep Idle | `543444c1c7ce` |
| `/Volumes/OC/EFI/OC/ACPI/SSDT-PWRB-PRW0.aml` | 为 `\_SB.PWRB` 注入 `_PRW`（Darwin 返回 `{0x6E, 0x03}`）与 `PRW0 ({0x6E, 0x03})`，在 Deep Idle 期间 arm EC GPE `0x6E` | `ba6803e53eba` |

### EFI Kext 新增（`/Volumes/OC/EFI/OC/Kexts/`）
| 文件 | 版本 / 来源 | 作用 | SHA-256（可执行文件前 12 位） |
|---|---|---|---|
| `/Volumes/OC/EFI/OC/Kexts/S0ixStandby.kext` | `v0.6.22` Release（`labrouss/S0ixStandby`，BSD-3-Clause） | 匹配 `PNP0D80`（`PEPD`），在 Deep Idle 睡眠/唤醒回调中调用 Intel/MS `_DSM`、修复 HPET 比较器阻塞、将无驱动 PCI 设备与 BE200 Wi-Fi 置入 D3hot、读取 `LPIT` `SLP_S0` 与 PMC 4KB 转储 | `4eb2488e5ff0` |

### `/Volumes/OC/EFI/OC/config.plist` 当前改动（SHA-256 前 12 位：`7b64de9a5877`）
- **`ACPI -> Add`**：末尾追加并启用 `SSDT-DEEPIDLE.aml`、`SSDT-PWRB-PRW0.aml`（原 9 项不变）。
- **`Kernel -> Add`**：末尾追加并启用 `S0ixStandby.kext`（`Arch = x86_64`；**不改动 Lilu / HybridPM / IntelXe 等既有顺序**）。
- **`Kernel -> Emulate`**：
  - `Cpuid1Data`：`e5060700000000000000000000000000`（由 Comet Lake `0xA0655` 切为 Ice Lake `0x706E5`，解锁 XCPM C10 / `PC10`）
  - `Cpuid1Mask`：`ffffffff000000000000000000000000`（不变）
- **`NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> boot-args`**：保留原有全部红线与显卡参数（含 `idlehalt=0 tlbto_us=0`），末尾追加 `-s0ixd3 -s0ixdbg -xcpm_ipi -s0ixpcidump -s0ixwifipm -s0ixpmcdump`：
  ```text
  -v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -s0ixdbg -xcpm_ipi -s0ixpcidump -s0ixwifipm -s0ixpmcdump
  ```
- **未改动项**：`ACPI -> Patch`、`Kernel -> Quirks`、`DeviceProperties`、`WhateverGreen`（保持禁用）、`Misc -> Boot -> HibernateMode`（原即为 `None`）均未做任何修改。

### macOS `pmset` 配置
```bash
sudo pmset -a hibernatemode 0 standby 0 powernap 0 tcpkeepalive 0
```

---

## 3. 需要同步进总仓 `H3C-MegaBook-Hackintosh` 的文件绝对路径

### 状态文档与实测日志
- `/Users/yuanshuai/Desktop/sleep/STATUS.md`
- `/Users/yuanshuai/Desktop/sleep/logs/lid-power-20261207-110952.log`

### ACPI 源码与编译产物（与当前 EFI 一致）
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.aml`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.aml`

### Kext 归档
- `/Users/yuanshuai/Desktop/sleep/kexts/S0ixStandby-0.6.22-Release.zip`
- `/Users/yuanshuai/Desktop/sleep/kexts/S0ixStandby.kext`

### S0ix 诊断与测功脚本（非 EFI 工具）
- `/Users/yuanshuai/Desktop/sleep/scripts/lid-power-test.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/sleep-power-test.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-status.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/s0ix-test.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/wake-report.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/sleep-loop.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/check-deepidle.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/lpm-status.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/pmc-dump.sh`
- `/Users/yuanshuai/Desktop/sleep/scripts/pmc-sleep-diff.sh`
- `/Users/yuanshuai/Desktop/sleep/tools/redact.sh`
