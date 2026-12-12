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
  - 原生驱动外置 USB4 NVMe 硬盘盒（如祥硕 ASMedia `ASM2464PD` `174c:2463`），走系统原生 `IONVMeController`（`PCIe Gen3 x4`、`8.0 GT/s`，支持 TRIM 与 S.M.A.R.T.）
- **热插拔、双口切换与冷启动 / 重启免拔插**：
  - 在激活新端口前自动收缩空置兄弟 TRP 的陈旧 `Subordinate Bus` 寄存器，彻底避免双口换插时的 `IOPCIFamily` 总线冲突
  - 遵循 USB4 规范 §6.9，在休眠 / 关机拆除隧道及开机遇到 `CLd` 锁死时自动执行下行端口复位（`PORT_CS_19.DPR`），并支持无缝接管 BIOS 预启动 PCIe 隧道，实现冷启动 / 重启免拔插即用
- **S0ix 睡眠 / 唤醒生命周期管理**：
  - 休眠前有序拆除 PCIe 隧道、停用 Control Ring 0 并释放 `ForcePower`；唤醒后自动恢复 SW CM 并重新枚举外设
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
