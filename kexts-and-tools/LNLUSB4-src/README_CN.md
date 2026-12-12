# LNLUSB4

[English](README.md) | **简体中文**

适用于 **Intel Lunar Lake-M** 集成雷电 4 / USB4 Native Host Interface（`8086:a833` / `8086:a834`）的原生 macOS 软件连接管理器（SW CM）内核驱动。

已在 **H3C MegaBook 14**（`Intel Core Ultra 5 228V`、macOS 26.7.3 Tahoe、OpenCore 1.0.8）上完成实机开发与全链路验证。

## 核心特性

- **原生 Lunar Lake USB4 软件连接管理器（SW CM）接管** —— 无需修改 DSDT / `SSDT-XOSI.aml`：
  - 依次评估 `TDM0._PS0`、Platform-Wide `\_SB._OSC` 与 USB4 `\_SB._OSC`（`ctrl = 0x0f`），从 BIOS 完整接管 USB4 控制权
  - 自动配置 `ForcePower`（`VS_CAP_22`）、`LTR`（`VS_CAP_15`）以及 Control Ring 0 DMA 队列与 MSI 中断
- **40 Gbps 双通道绑定与双向 PCIe 隧道**：
  - 自动解锁下行通道、启用 Gen3 × 2 双通道绑定（`40 Gb/s`），在两个全功能 Type-C 雷电 4 接口（`TRP0@7` `8086:a84e` 与 `TRP1@7,1` `8086:a84f`）上建立 `HopID = 8` 双向 PCIe 隧道
  - 原生驱动外置 USB4 NVMe 硬盘盒（如祥硕 ASMedia `ASM2464PD` `174c:2463`），走系统原生 `IONVMeController`（`PCIe Gen3 x4`、`8.0 GT/s`，支持 TRIM 与 S.M.A.R.T.），实测多队列裸盘读取达 **`1802.3 MB/s`**（`QD=16`，`256 KiB` 块，跑满 128 GB OEM SK hynix 盘极限）
- **热插拔、双口切换与冷启动 / 重启免拔插**：
  - 在激活新端口前自动收缩空置兄弟 TRP 的陈旧 `Subordinate Bus` 寄存器，彻底避免双口换插时的 `IOPCIFamily` 总线冲突
  - 遵循 USB4 规范 §6.9，在休眠 / 关机拆除隧道及开机遇到 `CLd` 锁死时自动执行下行端口复位（`PORT_CS_19.DPR`），并支持无缝接管 BIOS 预启动 PCIe 隧道，实现冷启动 / 重启免拔插即用
- **纯 MSI 事件驱动低功耗架构与 S0ix 睡眠 / 唤醒**：
  - 同步配置读写前直接硬件屏蔽 RX0 中断位，彻底消除虚假 MSI（稳态零冗余中断）
  - 两阶段自适应调度：开机/唤醒收敛后停止 2 秒常驻轮询（空闲 `event_driven_idle` 为 60 秒零 DMA 纯内存检查，连接状态 `event_driven_active` 为 30 秒零中断安全兜底），插拔由硬件 MSI 毫秒级触发
  - 全场景 S0ix 深度低功耗支持：启用 `enablePCIPowerManagement(kPCIPMCSPowerStateD3)`，休眠前有序拆除 PCIe 隧道、停用 Control Ring 0、释放 `ForcePower`、将 `00:0d.2` 置入 `D3hot`（`PMCSR = 0x000b`）并对称调用 `TDM0._PS3`；唤醒后恢复 `D0` + `TDM0._PS0` 与 `TRP0/1` `DevCtl2.LTR_EN`，热拔出时自动通过 `DevCtl2.LTR_EN` 脉冲与空置 `TRP` 无损 `D3hot → D0` 清理 PMC `0x1ba8` 残留 LTR（实机 `S0ixStandby` 测得冷启首睡 **`SLP_S0` `99.7%`–`99.9%`**，双口热插拔并拔空后再睡依然保持 **`97.5%+`（有效 halt 窗口约 `99.5%`）**）
- **macOS 原生「系统信息 → 雷雳/USB4」显示（`SPThunderboltDataType`）**：
  - 在不触发系统 `IOThunderboltFamily` 冲突的前提下，发布原生 `IOThunderboltController` / `IOThunderboltSwitchUSB4` / `IOThunderboltPort` 拓扑节点，实时展示 `UID`、`Domain UUID`、插孔状态与 `40 Gb/s` 协商速率
- **紧急关闭开关**：
  - 必要时在 `boot-args` 中加入 `-lnlusb4_off` 即可完全跳过驱动加载

## 编译方法

需要安装 Xcode Command Line Tools（包含 `Kernel.framework` 的 `macOS SDK`）：

```bash
make clean && make
```

编译产物位于 `build/LNLUSB4.kext`。

## 安装方式（OpenCore）

1. 将编译好的 `build/LNLUSB4.kext` 复制到 `EFI/OC/Kexts/LNLUSB4.kext`。
2. 在 `EFI/OC/config.plist` 的 `Kernel -> Add` 中新增并启用 `LNLUSB4.kext`。
3. **请勿**安装到 `/Library/Extensions`，也**不要**使用 `kmutil load` 写入 AuxKC。

## 代码结构

| 文件 | 职责说明 |
| --- | --- |
| `USB4Regs.hpp` | Lunar Lake NHI MMIO / PCI 配置寄存器、USB4 Router/Port/Lane/PCIe 配置空间定义、CRC-32C 校验与 Hop 路径构造器 |
| `LNLUSB4.hpp` / `LNLUSB4.cpp` | 核心 `IOService` 驱动：ACPI `_PS0`/`_OSC`、Control Ring 0、主/下游路由器管理、双通道绑定、PCIe 隧道、热插拔、DPR 冷启动恢复与 S0ix 电源管理 |
| `TBReportNodes.hpp` / `TBReportNodes.cpp` | 面向 macOS `SPThunderboltReporter` 的轻量级原生 `IOThunderbolt*` 节点实现 |
| `LNLUSB4_info.c` / `Info.plist` | 内核扩展入口元数据与 PCI 匹配字典（`0xa8338086`、`0xa8348086`） |
| `STATUS.md` | 详细的实机开发进度日志与 EFI 总仓同步说明 |

## 当前支持范围与已知限制

- **已实机验证**：USB4 链路管理、40 Gbps 双通道绑定、单级（`Depth = 1`）PCIe 隧道、双口热插拔/换插、冷启动/重启免拔插、S0ix 睡眠唤醒、原生「系统信息 → 雷雳/USB4」展示。
- **尚未实现（按需扩展）**：USB4 内部 DisplayPort 隧道（注：Type-C DP Alt Mode 走独立物理通道不受影响）、USB4 XDomain（雷电点对点网络）以及多级菊花链（`Depth >= 2`）。

## 移植到其他平台指南

本驱动 95% 的核心实现（ACPI `_PS0`/`_OSC` 接管、Control Ring 0 DMA、USB4 路由器/端口/通道状态机、40 Gbps 双通道绑定、PCIe 隧道、`DPR` 冷启动复位以及 `SPThunderboltReporter` 节点）均基于标准 USB4 与 Intel NHI 规范，可直接复用。

### 1. 其他 Intel Lunar Lake-M 笔记本（Core Ultra 200V 系列）

- **基本零改动，开箱即用**：`Info.plist` 已匹配 Lunar Lake 的两个 NHI 控制器（`8086:a833`、`8086:a834`），`discoverTRPBridges()` 已覆盖全部 4 个雷电根端口（`8086:a84e`～`8086:a851`），ACPI `_PS0`/`_OSC` 为动态查找，不依赖特定机型的 DSDT 路径。

### 2. 其他代际 Intel 集成雷电 4 / USB4（11～14 代、Meteor Lake、Arrow Lake）

通常只需改动 **2 处 PCI ID 映射**（以及 1 处可选显示名称）：

1. **`Info.plist`（`IOPCIMatch`）**：添加目标平台的 NHI PCI ID（格式 `0x<DeviceID>8086`，可通过 `ioreg` 或 Linux `lspci` 查找 Class `0c0340` 确认）：
   - Tiger Lake（11 代）：`0x9a1b8086`、`0x9a1d8086`
   - Alder Lake（12 代）：`0x463e8086`、`0x466d8086`
   - Raptor Lake（13/14 代）：`0xa73e8086`、`0xa76d8086`
   - Meteor Lake（酷睿 Ultra 1 代）：`0x7ec28086`、`0x7ec38086`
   - Arrow Lake：`0x77208086`、`0x77218086`（以实机 PCI ID 为准）
2. **`LNLUSB4.cpp`（`discoverTRPBridges()`）**：将对应 NHI 的 Device ID 映射到同代雷电 PCIe 根端口（`TRP0`～`TRP3`）的 Device ID（用于双口换插时自动收缩空置 TRP 的 `Subordinate Bus`，以及冷启动无缝接管预启动 PCIe 隧道）。
3. **`TBReportNodes.cpp`（`tbLookupModelName()`）** *（可选）*：可按需补充你平台 Host Router 的 `VID:DID` 名称映射。

### 3. AMD 锐龙 USB4（6000 / 7000 / 8000 / AI 300 系列）

- 在 `Info.plist` 中添加 AMD USB4 NHI 的 PCI ID（`1022:...`，Class `0c0340`）。
- 对 Intel 专有 PCI 配置空间操作加厂商判断（仅在 `vendor == 0x8086` 时执行 `assertForcePower()` 的 `VS_CAP_22` 与 `configureLTR()` 的 `VS_CAP_15/16`）。
- 调整 `discoverTRPBridges()`，改为匹配 AMD USB4 对应的下游 PCIe 根端口。

### 4. 移植前自检注意事项

- **确认系统未加载苹果自带 `IOThunderboltFamily`**（执行 `kextstat | grep IOThunderbolt`）：`TBReportNodes.cpp` 定义了 `IOThunderboltController` / `IOThunderboltSwitchUSB4` / `IOThunderboltPort` 供系统信息原生识别；若你的机器（常见于台式机独立雷电卡）已经加载了官方 `IOThunderboltFamily.kext`，需要关闭或重命名 `TBReportNodes` 以免发生内核类名冲突。
- **仅支持 SW CM（软件连接管理器）**：老款强制运行在固件 ICM 模式的独立雷电 3 控制器（如 Alpine Ridge / Titan Ridge）架构不同，不适用本驱动。
- **调试安全建议**：在新平台测试时请保留 OpenCore 引导项中的 `-lnlusb4_off` 应急关闭开关，并始终通过 OpenCore EFI 注入，切勿使用 `kmutil load` 写入系统 AuxKC。
<img width="820" height="602" alt="Snipaste_2026-12-12_19-20-34" src="https://github.com/user-attachments/assets/d7ca8cf9-f2ee-4108-bafa-255f9c9306ad" />
<img width="517" height="102" alt="Snipaste_2026-12-12_20-04-07" src="https://github.com/user-attachments/assets/9d1fddd7-812f-4eca-bfff-21cde795149a" />
