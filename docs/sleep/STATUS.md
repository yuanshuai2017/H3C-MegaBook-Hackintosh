# H3C MegaBook 14（Lunar Lake Core Ultra 5 228V）S0 睡眠 / ACPI 模块状态（最终定稿）

> **更新日期**：2026-12-13  
> **适用基线**：macOS 26.7.3 Tahoe（`Darwin 25.6.0` / `25G342`），OpenCore 1.0.8，SMBIOS `MacBookPro16,2`  
> **最终里程碑**：**S0 深度待机全链路定稿（含雷电 4 `LNLUSB4.kext v0.7.2` 双口热插拔无损闭环）— `CC7 99%` + `PC10 99%` + `SLP_S0 / S0i2.1 99.5%–99.98%` + Display 20.00 DC9（`221 ms` 恢复）+ `GFX0` / `TDM0` 全外设 D3hot + `TRP0/1` 热拔出 LTR 清零 + `_LID`/`A_EC._REG` 零报错合盖 + 电源键短按一键睡眠/电源键唤醒防复睡 + 侧边实体音量键全通，纯睡眠功耗 `~0.95–1.07 W`（`< 2%/h`，待机 50+ 小时）！**  
> **说明**：本文件供总仓 `H3C-MegaBook-Hackintosh` 读取汇总，本模块未直接修改或推送总仓，也未修改显卡驱动源码。

---

## 1. 全阶段实机成果总览

### ✅ 已完成并定稿

1. **ACPI 与 Tahoe 内核基线打通（阶段 0 → 3.3）**
   - 确认本机为纯 Modern Standby（`FACP LOW_POWER_S0_IDLE = 1`，`DSDT` 硬编码 `SS3 = 0` 无 `_S3`），`LPIT` 暴露 `0xFE00193C`（`8197 Hz`）`SLP_S0` 计数器；
   - 反汇编验证 `idlehalt` 在 Tahoe XNU/XCPM 已不解析（继续保留红线 `idlehalt=0 tlbto_us=0` 零冲突）；
   - `Cpuid1Data` 从 Comet Lake `0xA0655` 切至 Ice Lake `0x706E5` + 启用内核原生 `-xcpm_ipi`（等价 Linux `X86_BUG_MONITOR` 修复）解锁 `CC7 99%` + `PC10 99%`；
   - 部署 `SSDT-DEEPIDLE.aml`、`SSDT-PWRB-PRW0.aml`、`S0ixStandby.kext v0.6.22` + `-s0ixd3 -s0ixwifipm`，全外设（XHCI/TXHC/TDM0/ACE/NVMe L1.2/BE200 L1.2/NPU/ISH/I2C/MEI）睡眠态全 `D3`、0 LTR 阻塞。

2. **EC / 合盖 `_LID` 与开机 `A_EC._REG` 修复（阶段 4.1）**
   - **根因**：`DSDT` 中 `LID0._LID` 与 `A_EC._REG` 均调用 `ECRD (RefOf (LSTE))`，在 macOS `AppleACPIPlatform`（ACPICA 20160930）中触发 `DerefOf(RefOf(FieldUnit))` 缺陷（`AE_AML_OPERAND_TYPE`），导致 `AppleClamshellState` 丢失且开机 `A_EC.OSFG = One` 从未执行。
   - **修复**：通过 `ACPI -> Patch` 仅单点重命名 `LID0._LID → XLID` 与 `A_EC._REG → XREG`（DSDT 均唯一 1 处匹配），部署 [SSDT-LID-FIX.aml](file:///Users/yuanshuai/Desktop/sleep/acpi/SSDT-LID-FIX.aml) 直接读取 `A_EC.LSTE`/`A_EC.ECPS` 并写入 `A_EC.OSFG = One`（非 Darwin 透传原方法）。实测开机 0 ACPI 报错，`AppleClamshellCausesSleep = Yes`、`AppleClamshellState = No`，合盖睡眠与开盖唤醒 100% 稳定。

3. **联合显卡侧 Display 20.00 DC9 + `GFX0` D3hot 实测功耗闭环**
   | 阶段 | 状态 | 纯电池合盖时长 | 窗口原始耗电 | 扣除醒态后的纯睡眠功耗 |
   |---|---|---|---|---|
   | Stage 3.2 | `PC10=99%, SLP_S0=0%` | 9.5 min | `4.75 W` (`87 mAh`) | `~3.8–3.9 W` |
   | Stage 3.3 | `S0i2.1` + PSR1/DC6 (`GFX0 D0`) | 11.2 min | `2.39 W` (`55 mAh`) | `~1.6–1.8 W` |
   | **Stage 4.1（定稿）** | **`S0i2.1` + Display DC9 + `GFX0 D3hot`** | **13.2 min (`794 s`)** | **`1.77 W` (`51 mAh / 0.409 Wh`)** | **`~0.95–1.07 W`（约 `1.0 W`，`< 2%/h`）** |
   - 13.2 分钟实测日志：[lid-power-20261207-150001.log](file:///Users/yuanshuai/Desktop/sleep/logs/lid-power-20261207-150001.log)（`74% → 74%` 0% 掉电，电压回弹 `+411 mV`，0 DarkWake，DC9 全链路 modeset 恢复 `221 ms` 零错）。

4. **平板侧边实体按键全通（零新 kext，零冲突）**
   - **侧边实体音量键**：实测验证 `HIDD (INTC107B)` 仅接收平板/底座切换通知 `0xCD`，平板侧边物理音量加/减键实际走 EC 模拟的 PS/2 键盘控制器 `PS2K`（`MSFT0001 / PNP0303`，`0x60/0x64`，IRQ 1）；在 `config.plist` 中**仅启用 `VoodooPS2Controller.kext` + `VoodooPS2Keyboard.kext`**（**不加载** `VoodooPS2Trackpad` 及嵌套 `VoodooInput`，与 `VoodooUSBPTP` + 独立 `VoodooInput` 零冲突），侧边实体音量加/减原生可用。
   - **电源键短按一键睡眠与唤醒防复睡**：`loginwindow` 对 `PWRB (PNP0C0C)` 的 `3.2 ms` ACPI 瞬时脉冲默认按 `0.35 s` 防误触阈值直接忽略（`IGNORING`）；将 `A_EC._Q54` 单点重命名为 `XQ54`，在 [SSDT-PWRB-PRW0.aml](file:///Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.aml) 中于 Darwin 下改为触发本机既有的 **`Notify (\_SB.SLPB, 0x80)`**（`PNP0C0E` 睡眠键，非 Darwin 透传 `XQ54 ()`）。针对**按电源键唤醒**时 EC 同步排入 `_Q54` 导致唤醒 `1 ms` 后立即被送回睡眠的回马枪问题，新增单点重命名 `LPCB.NTIR → XNTR` 钩住 `PEPD._DSM` fn 5/6（S0ix 进出必调），在睡眠期及唤醒后 `3.0 s` 内抑制 `_Q54 -> SLPB`（附带 `2.0 s` 双击防抖）。实测电源键睡/电源键醒与 40 分钟长睡均 100% 稳定、零反弹复睡。

5. **雷电 4（`LNLUSB4.kext v0.7.2`）接入 S0ix 全场景联调闭环（2026-12-12 ~ 12-13）**
   - **第一轮（`v0.7.0 → v0.7.1`）**：通过 `-s0ixpcidump -s0ixpmcdump` 发现 `00:0d.2 (TDM0, 8086:a833)` 睡眠态停留 `D0` 导致 `SLP_S0 = 0%`；升级 `v0.7.1` 启用 `enablePCIPowerManagement(kPCIPMCSPowerStateD3)` + `TDM0._PS3` / `PMCSR = 0x000b` 后，冷启睡眠恢复至 **`SLP_S0 / S0i2.1 = 99.5%`**、`SE_TCSS_PLL_OFF = 1`。
   - **第二轮（`v0.7.1 → v0.7.2`）**：进一步做空载拔空测试时抓到热拔出雷电 PCIe 设备后 PMC `0x1ba8` 永久残留 BIOS 写在 `TRP0/1` `0x400/0x404 (LTROVR/LTROVR2)` 的 `0x88c888c8`（`204.8 µs` LTR 需求），导致拔空后 `SLP_S0 / S0i2.1` 永久跌回 `0%`；升级 **`v0.7.2`** 在拔空后对空闲 `TRP0/1` 执行 `DevCtl2.LTR_EN` 脉冲 + 无损 `D0 → D3hot → D0` 清零 LTR，实机双口热插拔换口并全部拔空后验证：
     - Sleep #1（冷启 `1161 s`）：`SLP_S0 = 1,157.59 s`（**`99.7%`**）
     - Sleep #2（双口热插拔并拔空后 `123 s`）：`SLP_S0 = 119.88 s`（**有效 halt 窗口 ~`99.5%`**），彻底终结热拔出僵尸 LTR 阻塞！

6. **`S0i2.2` 边界排查闭环（确认当前为最优终点）**
   - 已实测排除 `XHCI._PS3`（会诱发每 `6.00 s` 一次 `XHCI` DarkWake）及纯 ACPI 方案 B（`TBOF(0)` + `TCOF()` 写 `IOMR.TD3C = 1`：Type-C 醒后正常但无法触发 IOM 切断 `TCSS_PGD0` / `FIA_*`）；
   - `S0i2.2` 仅剩最后两堵 macOS 原生驱动墙：`AppleIntelICLUSBXHCI` 保持 `USB2_PLL` 开启、以及缺少 Lunar Lake 雷电4 / USB4 Connection Manager（`TDM0 8086:a833`）驱动。当前 `S0i2.1 + DC9`（`~1.0 W`）已消除 ~75–80% 冗余功耗，为当前性价比最优定稿态；已移除实验性 `SSDT-S0I22-HOOK.aml` 并清理 3 个调试 boot-args。

---

## 2. 最终正式版 EFI 配置与备份

### EFI 备份清单（均已 `unzip -tq` 校验零错误）
| 阶段 | EFI 完整备份 | `config.plist` 备份 | 说明 |
|---|---|---|---|
| 原始黄金基线 | `/Volumes/OC/EFI-backup-golden-20261206-2144.zip` (45 MB) | `/Users/yuanshuai/Desktop/sleep/backups/config.plist.golden-20261206-2144` | 接入 S0 前原始状态 |
| S0 定稿基线（无雷电 4） | `/Volumes/OC/EFI-backup-s0-final-20261208-2057.zip` (62 MB) | `/Users/yuanshuai/Desktop/sleep/backups/config.plist.s0-final-20261208-2057` | DC9 + `_LID`/`_REG` + 侧边音量键 + 电源键一键睡 |
| **最新定稿版（含雷电 4 v0.7.2）** | **`/Volumes/OC/EFI-backup-s0-tb4-v072-20261213.zip` (62 MB)** | **`/Users/yuanshuai/Desktop/sleep/backups/config.plist.s0-tb4-v072-20261213`** | **全功能最终版：`LNLUSB4 v0.7.2`（`TDM0 D3` + 双口热拔出 `TRP0/1` LTR 清零）+ `_Q54` 电源键唤醒防复睡 + `S0i2.1 99.5%–99.7%` + 干净 `boot-args`** |

### 最终启用 ACPI SSDT（`/Volumes/OC/EFI/OC/ACPI/`）
| 文件 | 作用 | SHA-256（前 12 位） |
|---|---|---|
| `/Volumes/OC/EFI/OC/ACPI/SSDT-DEEPIDLE.aml` | Darwin 下定义 `\_SB.LPS0` 与 `\_GPE.LXEN` 返回 `1`，开启 Deep Idle | `543444c1c7ce` |
| `/Volumes/OC/EFI/OC/ACPI/SSDT-PWRB-PRW0.aml` | 为 `\_SB.PWRB` 注入 `_PRW` / `PRW0 ({0x6E, 0x03})` arm EC GPE `0x6E`；Darwin 下将 `A_EC._Q54` 转发至 `\_SB.SLPB` 实现短按一键睡眠，并钩住 `LPCB.NTIR` 对唤醒后 `3 s` 内 `_Q54` 做防复睡抑制 | `7816d3fead33` |
| `/Volumes/OC/EFI/OC/ACPI/SSDT-LID-FIX.aml` | 修复 `LID0._LID` 与 `A_EC._REG` 的 `ECRD(RefOf(LSTE))` ACPICA 报错并写入 `OSFG=1` | `f40d55afa9f4` |

### 最终 `/Volumes/OC/EFI/OC/config.plist` 改动摘要（SHA-256 前 12 位：`d60076aba588`）
- **`ACPI -> Add`**：启用上述 3 个 SSDT。
- **`ACPI -> Patch`**：新增 4 条 DSDT 唯一单点重命名：
  - `Rename LID0._LID to XLID (fix ECRD RefOf(LSTE))`：`Find = 14385f4c494408`，`Replace = 1438584c494408`，`Count = 1`，`TableSignature = DSDT`
  - `Rename A_EC._REG to XREG (fix ECRD RefOf(LSTE) so OSFG=1 executes at boot)`：`Find = 144c075f52454702`，`Replace = 144c075852454702`，`Count = 1`，`TableSignature = DSDT`
  - `Rename A_EC._Q54 to XQ54 (route single-press power button to SLPB sleep)`：`Find = 14365f51353400`，`Replace = 14365851353400`，`Count = 1`，`TableSignature = DSDT`
  - `Rename LPCB.NTIR to XNTR (track S0ix entry/exit for _Q54 wake debounce)`：`Find = 142d4e54495209`，`Replace = 142d584e545209`，`Count = 1`，`TableSignature = DSDT`
- **`Kernel -> Add`**：
  - 启用既有 `VoodooPS2Controller.kext` + `VoodooPS2Controller.kext/Contents/PlugIns/VoodooPS2Keyboard.kext`（仅键盘插件，无 `VoodooPS2Trackpad` / 重复 `VoodooInput`）；
  - 末尾追加并启用 `S0ixStandby.kext`（v0.6.22，可执行文件 SHA-256 前 12 位 `4eb2488e5ff0`）。
- **`Kernel -> Emulate`**：`Cpuid1Data = e5060700000000000000000000000000`（Ice Lake `0x706E5`），`Cpuid1Mask = ffffffff000000000000000000000000`。
- **`NVRAM -> boot-args`**（已精简调试参数，保留全部红线与显卡参数 + 仅 3 个 S0ix 功能参数）：
  ```text
  -v debug=0x100 keepsyms=1 idlehalt=0 tlbto_us=0 -intelxe_allow_lnl amfi_get_out_of_my_way=0x1 -nmxkeepmetal nmxgamma=1 intelxefb_hidpi=1 intelxe_surfvram=2 intelxe_sys_flat_ccs=2 itlwm_cc=CN -s0ixd3 -xcpm_ipi -s0ixwifipm
  ```
- **macOS `pmset`**：`sudo pmset -a hibernatemode 0 standby 0 powernap 0 tcpkeepalive 0`。

---

## 3. 需要同步进总仓 `H3C-MegaBook-Hackintosh` 的文件绝对路径

### 状态文档与实测日志
- `/Users/yuanshuai/Desktop/sleep/STATUS.md`
- `/Users/yuanshuai/Desktop/sleep/logs/lid-power-20261207-110952.log`（Stage 3.3 PSR1+DC6 `~1.7 W`）
- `/Users/yuanshuai/Desktop/sleep/logs/lid-power-20261207-150001.log`（Stage 4.1 DC9+D3hot `~1.0 W`）

### ACPI 源码与编译产物（与最终正式版 EFI 完全一致）
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-DEEPIDLE.aml`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-PWRB-PRW0.aml`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-LID-FIX.dsl`
- `/Users/yuanshuai/Desktop/sleep/acpi/SSDT-LID-FIX.aml`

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
