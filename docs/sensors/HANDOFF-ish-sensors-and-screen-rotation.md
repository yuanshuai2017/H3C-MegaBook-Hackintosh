# H3C MegaBook 14 (Lunar Lake) 交接文档：屏幕旋转 + Intel ISH 传感器驱动

> **创建日期**：2026-12-08  
> **目标方向**：
> 1. **内建屏旋转（0° / 90° / 180° / 270°）**：先在 `IntelXeFB` + macOS `CoreGraphics` 层面打通稳定的手动旋转与触控坐标适配；
> 2. **Intel ISH (`8086:a862`) / 传感器驱动移植**：打通重力加速度计（自动旋转）、环境光传感器 ALS（原生自动亮度，联动已有 OLED 背光）、以及可选的人体接近感应 HPD；同时解决未驱动设备常驻 `D0` 的功耗问题。

---

## 1. 硬件与当前系统环境

* **机型**：H3C MegaBook 14（二合一平板/笔记本形态，无风扇被动散热，原厂 `PL1=12W / PL2=25W`）
* **CPU**：Intel Core Ultra 5 228V（Lunar Lake，`model 0xBD`，4 P-core + 4 LP-E core，32 GB 片上 LPDDR5X）
* **GPU & 内建屏**：Intel Arc 130V（`8086:64a0`），内建屏 `2880×1800 @ 120 Hz OLED`（2x HiDPI `1440×900`，支持 `intel-hdr-nits` 背光控制 `debug.intelxefb_bl` 0..1024）
* **系统**：macOS 26.7.3 (Build `25G342`)，SMBIOS `MacBookPro16,2`
* **当前已运行的关键 Kext**：
  * 显卡栈：`IntelXe` / `IntelXeFB` / `NMXAccel` / `NMXAGDC` (`0.1.7`) — Metal 3 加速与 120 Hz 拖窗均已跑通
  * CPU 电源：`HybridPM` (`0.1.9`) — 已内置内核态插拔电自动切档（AC `epp=64, eet_off=1`；Battery `epp=96, eet_off=0`）、低电量模式 P 核限频及休眠唤醒 EET 恢复（源码在 `/Users/yuanshuai/Desktop/CPU/HybridPM/`）
  * 休眠：`S0ixStandby` (`0.6.22`)，配 `-s0ixd3 -xcpm_ipi -s0ixwifipm`
  * 输入与外设：`VoodooPS2Controller/Keyboard`（键盘）、`VoodooUSBPTP` (`1.1.0`，USB 触控板）、`AppleACPILid` (`LID0` 合盖)、`BrightnessKeys` (`1.0.4`)、`VirtualSMC` (`1.3.9`) + `SMCBatteryManager`
* **重要路径与仓库**：
  * 显卡主仓库：`/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver`
    * 当前分支：`lnl-130v-typec-display`（上游 `yusufklncc/intel-gpu-macos-driver` 的 PR #17 目前为 `open` 状态，**请勿直接弄脏该分支**，开发请另建新分支或在独立目录进行）
  * MacKernelSDK 与 Lilu 依赖：`/Users/yuanshuai/Desktop/intel-arc130v/deps/external/MacKernelSDK` 与 `.../Lilu`
  * OpenCore EFI 盘：`/Volumes/OC/EFI/OC/`（`config.plist` 与 `Kexts/`）
  * 整机配置仓库：`/Users/yuanshuai/Desktop/H3C-MegaBook-Hackintosh`

---

## 2. 本机传感器相关 PCI / ACPI 实测快照

已通过 `ioreg` 实测确认的相关设备状态（开机亮屏时均无驱动，停在 `pm=2 (D0)`）：

| 设备节点 | PCI 位置 | VID:DID | Class | 说明 |
|---|---|---|---|---|
| `OSE0@13` | `00:13.0` | `8086:a862` | `078000` | Lunar Lake-M ISH 5.8（**已确认本机传感器不走 ISH，而是挂在 `I2C2` 上！** `OSE0` 可直接置 D3 省电） |
| `ISHD@120000` | — | — | — | ACPI 路径 `/_SB/PC00/ISHD@120000`（未注册） |
| `I2C0@15` | `00:15.0` | `8086:a878` | `0c8000` | LPSS I2C 控制器（ACPI 下无子设备，无驱动） |
| `I2C2@15,2` | `00:15.2` | `8086:a87a` | `0c8000` | **重要发现！挂有两大物理传感器（均 `_STA=15` 启用）**：<br>• `GYRB@0` (`BOSC0200`) = **Bosch BMC150/BMA250E 三轴加速度计**（用于自动旋转）<br>• `LSRD@0` (`CPLM3218`) = **Capella CM32181 环境光传感器 ALS**（用于自动亮度） |
| `I2C4@19` | `00:19.0` | `8086:a850` | `0c8000` | **挂有触控屏（`_STA=15`）**：<br>• `TPNL` (`GXTP7386`, `compatible=PNP0C50`) = **Goodix GT7386 标准 I2C-HID 触摸屏**（`IOInterruptSpecifiers=<5400000003000000>`） |
| `NPU0@B` | `00:0b.0` | `8086:643e` | `120000` | Intel NPU（无驱动，macOS 无法使用，由 `HybridPM` 置 `D3hot` 省电） |

> **已知硬坑警告（避雷）**：
> 1. **严禁开启亮屏 `debug.intelxefb_psr=1`**！本机 120 Hz DSC OLED 面板（`DPCD 0070=0x01, 0071=0x00`）开启亮屏 PSR1 会花屏 1 秒后直接硬死机（睡眠用 `psr_sleep=1` + `dc9=1` 正常）。
> 2. **严禁删除 `tlbto_us=0` 和 `-xcpm_ipi`**：这是 Tahoe 内核实际解析的 Lunar Lake 防卡死/防睡眠唤醒丢失核心参数（注：`idlehalt=0` 经内核二进制扫描已证实不再解析，已从 `config.plist` 移除）。

---

## 3. 实施路线图（两大解耦模块）

### 模块一：macOS 内建屏旋转（先独立打通手动旋转）

**现状调研**：已检索 `IntelXeFB` 源码，目前尚无任何 `Rotate` / `Transform` 相关实现。macOS 虽然在「系统设置 → 显示器」里对 `Connection Type: Internal` 隐藏了旋转下拉菜单，但底层 `IOFramebuffer` + `WindowServer` 旋转管线完整存在。

**推荐技术方案（最稳，避开硬件平面 Tile4 旋转深坑）**：
1. **驱动侧（`IntelXeFB`）——Metal 合成旋转路线**：
   * 在 `IntelXeFB` 中实现 `IOFramebuffer` 旋转支持：调研并补齐 `kIOFBRotateFlags`、`kIOFBTransformAttribute`（`setAttribute` / `getAttribute`）以及 `getInformationForDisplayMode` / `getTimingInfoForDisplayMode` 的旋转状态交互；
   * 目标是让 `WindowServer` 利用已跑通的 **`IntelXe` Metal 合成器**在渲染阶段将整帧旋转 `90° / 180° / 270°`，依然扫出到原来的横屏帧缓冲——这样完全不用折腾 Display 20.00 硬件平面 90° Tile4 旋转，且 120 Hz 几乎零性能开销。
2. **用户态触发验证**：
   * 驱动声明支持后，先用 `displayplacer` 或编写极简 C 工具调用 `IOFBSetTransform` / `CGSConfigureDisplayRotation` 测试一键切换 `0° / 90° / 180° / 270°`。
3. **触控与手写笔坐标验证**：
   * 旋转至竖屏后验证光标、触摸屏（以及手写笔如有）坐标是否自动跟随；若未跟随，在对应 HID/触控驱动层增加 4 行 `(x, y)` 旋转映射。
4. **（注：内建屏 60 Hz 档位已就绪）**：
   * `IntelXeFB` 已通过 EDID + LRR（`intel_set_transcoder_timings_lrr`）原生暴露了 `2880×1800 @ 60 Hz` 与 `120 Hz`（可在系统设置直接切换），无需重复开发。

---

### 模块二：I2C 物理传感器驱动（**重大利好：无需移植 ISH！开发难度大降一个数量级**）

已从 `IOACPIPlane` 直接确认本机传感器与触控屏**全部挂在 LPSS I2C 上**（`_STA=15`）：
* **`I2C2` (`00:15.2`, `8086:a87a`)**：
  1. **`GYRB@0` (`BOSC0200`)** — Bosch BMC150 / BMA250E 三轴加速度计（对应 Linux `drivers/iio/accel/bmc150-accel-core.c`，标准 I2C 寄存器直接读 X/Y/Z 三轴加速度）；
  2. **`LSRD@0` (`CPLM3218`)** — Capella CM32181 环境光传感器 ALS（对应 Linux `drivers/iio/light/cm32181.c`，读 16-bit ALS 寄存器直接换算 Lux）。
* **`I2C4` (`00:19.0`, `8086:a850`)**：
  3. **`TPNL` (`GXTP7386`, `PNP0C50`)** — Goodix GT7386 标准 I2C-HID 触摸屏（如尚未驱动，后续也可配合 `VoodooI2C` + `VoodooI2CHID` 一并启用）。

#### Step 0：给 `VoodooI2C` 适配 Lunar Lake LPSS I2C PCI ID
* 检查 `VoodooI2C`（Lunar Lake `8086:a878` / `a87a` / `a850` LPSS I2C 控制器驱动匹配表与时钟/复位参数，参考 Linux `intel-lpss-pci.c` 中 Lunar Lake 条目），先让 `I2C2`（及可选 `I2C4`）正常枚举总线并读出从设备地址（从 DSDT `I2C2` 的 `_CRS` 获取 `BOSC0200` 与 `CPLM3218` 的 7-bit I2C 地址）。

#### Step 1：编写极简 I2C 传感器驱动（仅需几百行代码）
* **`BOSC0200`（加速度计）**：初始化电源/量程寄存器，低频轮询（如 5 Hz）或中断读取 `(ax, ay, az)`，通过 `sysctl` 或 `IOUserClient` 暴露给旋转守护进程；
* **`CPLM3218`（环境光 ALS）**：初始化 ALS 增益/积分时间，低频（如 1–2 Hz）读 Lux 值，向上对接 `VirtualSMC` (`ALV0`/`ALSL`) 或直接平滑联动 `debug.intelxefb_bl` 实现自动亮度。

#### Step 2：macOS 功能对接
1. **自动旋转屏幕**：用户态轻守护进程监听三轴加速度 `(ax, ay, az)`，加入防抖迟滞（如倾斜 >55° 持续 0.4 s），调用模块一接口切换 `0°/90°/180°/270°`，并提供菜单栏/命令行“锁定旋转”开关。
2. **原生自动亮度（ALS）**：对接 `VirtualSMC` 或平滑联动 `debug.intelxefb_bl`。
3. **（可选）触摸屏**：为 `I2C4` 下的 `GXTP7386` (`PNP0C50`) 接入 `VoodooI2CHID`，并在竖屏旋转时同步触摸坐标。

---

## 4. 安全开发约束
* 修改或替换任何 kext 到 `/Volumes/OC/EFI/OC/Kexts/` 前，**必须先备份原 kext 到桌面独立备份目录**（不要把 `.bak` kext 留在 `EFI/OC/Kexts/` 里），修改 `config.plist` 前同样备份并用 `plutil -lint` 校验。
* 不要改动 `/Users/yuanshuai/Desktop/intel-arc130v/intel-gpu-macos-driver` 的当前分支 `lnl-130v-typec-display`（保持 PR #17 干净）；如需修改 `IntelXeFB` 实验旋转，请另建实验分支或拷贝独立目录编译。
