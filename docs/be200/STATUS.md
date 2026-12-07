# BE200-WIFI 状态汇总（供 H3C-MegaBook-Hackintosh 总仓同步）

> 最后更新：2026-12-07  
> 目标硬件：Intel Wi-Fi 7 BE200（Wi-Fi PCI `8086:272B`，蓝牙 USB `8087:0036` @ `HS06` 内建口）  
> 验证系统：macOS 26.7.3 Tahoe（Build `25G342`，Darwin `25.6.0`，x86_64）

---

## 1. 当前进度与状态摘要

* **Wi-Fi 驱动（`AirportItlwm-Tahoe-BE200.kext`）**：
  * **上游基线**：`Ersiter/Eric-AirportItlwm` `main` 分支 commit `f821a0a2d3fea46a0ed015abf73eb571115098c1`（版本号 `2.4.0_FIX41_20261202`，内嵌 BE200 固件 `iwlwifi-gl-c0-fm-c0-92.ucode` / `92.67ce4588.0` + `.pnvm`，使用固定 `MacKernelSDK` commit `3f750085caa17ec3a7880f11c11bf4f48cd6a164` + `scripts/prepare_tahoe_sdk.py` 编译）。
  * **本地自研补丁**：
    * `0001-wcl-iwx-multi-ssid-hidden-scan.patch`：修复 macOS 26 Tahoe `apple80211ScanRequest` 原生多 SSID 列表硬编码 `== 2` 及 BE200 `iwx_umac_scan_v17` 仅填充单槽位 `direct_scan[0]` 的问题，支持最多 10 个定向/隐藏 SSID 扫描。
    * `0002-net80211-fix-oui-cpp-lifetime-ub.patch`：修复 `ieee80211.h` 中 `IEEE80211_OUI` / `MICROSOFT_OUI` 等宏在 C++ 编译模式下因复合字面量临时对象生命周期结束导致 `ieee80211_add_rsn_body()` 写出悬空栈垃圾（`ff:ff:ff` 替代 `00:0f:ac`），从而被随身 Wi-Fi / 严格 AP 拒绝关联（IEEE 802.11 `status=40 IE_INVALID`）的 Bug（已向上游提交 PR：https://github.com/Ersiter/Eric-AirportItlwm/pull/11）。
  * **构建产物**：Release 版，UUID `1C06150B-5907-3B0F-B1C7-6CA6FA3242DE`，体积约 18.7 MB（`__text` ~818 KB，其余为压缩固件）。
* **蓝牙驱动套件（BE200 USB `8087:0036`）**：
  * `IntelBluetoothFirmware.kext` `v2.4.0`（UUID `F9DD55B4-27C6-39D5-AAFC-C599DB3DEBCA`，含 `IntelBluetoothFirmware_0036`）
  * `IntelBTPatcher.kext` `v2.4.0`（UUID `06D53ACB-3381-3B25-BBA8-403841B1AE25`）
  * `BlueToolFixup.kext` `v2.7.5` Release（来自 `Ersiter/Eric-BlueToolFixup` commit `584c519`，UUID `D5B1BB4A-A739-31ED-87C4-01D55868DC6A`，默认开启 BE200 / AirPods FastConnect A2DP 修复）
* **已完成功能**：
  * ✅ 原生 macOS Wi-Fi 菜单连接（无需 HeliPort / 无需 OCLP Root Patch），支持 802.11a/b/g/n/ac/ax/be、5GHz 80MHz 实测 867 Mbps（MCS 9）、国家码 `CN`（`itlwm_cc=CN`）。
  * ✅ 解决旧版 `FIX31-20261109` 搭配 FlClash TUN（`utun4`）时频繁出现 `iwx_watchdog` 超时与 `TX_CMD (0x1c)` 固件 `ADVANCED_SYSASSERT`（`0x201032ff`）断连问题；新版运行期间 `FirmwareErrorCount = 0`、`RxBadRbid = 0`、`RxFragments = 0`。
  * ✅ 多 SSID / 隐藏 Wi-Fi 自动扫描补丁已合入并验证生效。
  * ✅ 修复 RSN IE OUI C++ 生命周期 UB（`ff:ff:ff` -> `00:0f:ac`），已实测验证解决随身 Wi-Fi / 严格 AP 关联报 `status=40 (IE_INVALID)` 问题。
  * ✅ BE200 蓝牙正常开启并加载固件（`Address: B8:F7:75:82:E9:1F`、`State: On`、`Firmware: v17222 c17222`、`Transport: USB`）。
* **已知问题**：
  * ⚠️ **冷启动偶发 1 秒超时自停**：高负载冷启动时 `iwx_init()` 等待进入 `SCAN` 状态的 1 秒超时（`ItlIwx.cpp:20420`）可能偶发触发 `iwx_stop()`，导致 Wi-Fi 停留在 `driver unavailable`；手动关闭再打开 Wi-Fi（或执行 `networksetup -setairportpower en1 off && sleep 1 && networksetup -setairportpower en1 on`）即可秒恢复，暂未打超时放宽补丁。
  * ⚠️ **AirDrop（AWDL）暂不可用**：BE200 在 macOS 26 Tahoe 上 `-itlawdl` 仍处于上游实验阶段（AirDrop 列表为空且单射频分时可能影响 Wi-Fi 稳定性），当前默认关闭。
  * ⚠️ **FlClash TUN MTU**：建议将 FlClash TUN MTU 从默认 `9000` 调整为 `1500` 以降低大包重组压力。
* **下一步计划**：
  * 持续观察 `FIX41 + MultiSSID` 的日常与休眠唤醒稳定性；
  * 如冷启动 1 秒超时频发，可按需放宽 `iwx_init` 等待超时至 5 秒并增加 `iwx_init_task` 一次自动重试；
  * 跟进 `Ersiter/Eric-AirportItlwm` 后续正式 Release 与 BE200 AirDrop/MLO 进展。

---

## 2. 待同步产物清单

| 类型 | 本地完整绝对路径 | 目标位置（总仓内） | 说明 |
| --- | --- | --- | --- |
| Wi-Fi Kext（主力） | `/Users/yuanshuai/Desktop/BE200-WIFI/AirportItlwm-Tahoe-FIX41-MultiSSID-RSNFix-Release.kext` | `EFI/OC/Kexts/AirportItlwm-Tahoe-BE200.kext` | **同步时需重命名为 `AirportItlwm-Tahoe-BE200.kext`**（UUID `1C06150B-5907-3B0F-B1C7-6CA6FA3242DE`） |
| 蓝牙固件 Kext | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/IntelBluetooth-v2.4.0/IntelBluetoothFirmware.kext` | `EFI/OC/Kexts/IntelBluetoothFirmware.kext` | OpenIntelWireless `v2.4.0`（支持 BE200 `8087:0036`） |
| 蓝牙补丁 Kext | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/IntelBluetooth-v2.4.0/IntelBTPatcher.kext` | `EFI/OC/Kexts/IntelBTPatcher.kext` | OpenIntelWireless `v2.4.0`（勿同时放 `IntelBluetoothInjector.kext`） |
| 蓝牙协议栈修复 Kext | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/BlueToolFixup-2.7.5/BlueToolFixup.kext` | `EFI/OC/Kexts/BlueToolFixup.kext` | `Ersiter/Eric-BlueToolFixup` `v2.7.5` Release |
| 无线诊断脚本（可选） | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/BlueToolFixup-2.7.5/Collect-EricWirelessDiagnostics.command` | `scripts/Collect-EricWirelessDiagnostics.command` | 上游官方 Wi-Fi / 蓝牙问题日志收集脚本 |
| Wi-Fi 社区诊断脚本（可选） | `/Users/yuanshuai/Desktop/BE200-WIFI/Test-20261116/Collect-WiFi-Community.command` | `scripts/Collect-WiFi-Community.command` | 断连/固件崩溃现场诊断归档脚本 |
| 原始归档参考（可选） | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/BlueToolFixup-2.7.5-Release.zip` | `kexts-and-tools/BlueToolFixup-2.7.5-Release.zip` | `Eric-BlueToolFixup 2.7.5` 原始压缩包 |
| 原始归档参考（可选） | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/IntelBluetooth-v2.4.0.zip` | `kexts-and-tools/IntelBluetooth-v2.4.0.zip` | `IntelBluetoothFirmware v2.4.0` 原始压缩包 |

> 注：`/Users/yuanshuai/Desktop/BE200-WIFI/AirportItlwm-Tahoe-FIX41-20261202-Release.kext` 为未打多 SSID 补丁的对照版本，`/Users/yuanshuai/Desktop/BE200-WIFI/AirportItlwm-Tahoe-Test-20261116.zip` 为旧版测试包，无需同步进 `EFI/OC/Kexts/`。

---

## 3. `EFI/OC/config.plist` 增量改动说明

### 3.1 `Kernel -> Add`（加载顺序要求）

1. **前置依赖顺序**：`Lilu.kext`（`v1.7.3`）必须位于最前；`USBToolBox.kext` + `UTBMap.kext`（其中 BE200 蓝牙所在内建 USB 端口 `HS06` 必须设为 `UsbConnector = 255`）需启用。
2. **更新/确认 Wi-Fi 条目**（仅适配 macOS 26.4+ Tahoe）：
   * `BundlePath`: `AirportItlwm-Tahoe-BE200.kext`
   * `ExecutablePath`: `Contents/MacOS/AirportItlwm`
   * `PlistPath`: `Contents/Info.plist`
   * `Arch`: `x86_64`
   * `MinKernel`: `25.4.0`
   * `MaxKernel`: `25.99.99`
   * `Enabled`: `true`
   * `Comment`: `Intel Wi-Fi 7 BE200 (Eric-AirportItlwm FIX41 MultiSSID for macOS 26.4+ Tahoe)`
3. **新增蓝牙条目**（按以下顺序放在 `Lilu.kext` 之后；**不要**添加或启用 `IntelBluetoothInjector.kext`）：
   1. `IntelBluetoothFirmware.kext`
      * `Arch`: `x86_64` | `ExecutablePath`: `Contents/MacOS/IntelBluetoothFirmware` | `PlistPath`: `Contents/Info.plist` | `MinKernel`: `""` | `MaxKernel`: `""` | `Enabled`: `true`
   2. `IntelBTPatcher.kext`
      * `Arch`: `x86_64` | `ExecutablePath`: `Contents/MacOS/IntelBTPatcher` | `PlistPath`: `Contents/Info.plist` | `MinKernel`: `""` | `MaxKernel`: `""` | `Enabled`: `true`
   3. `BlueToolFixup.kext`
      * `Arch`: `x86_64` | `ExecutablePath`: `Contents/MacOS/BlueToolFixup` | `PlistPath`: `Contents/Info.plist` | `MinKernel`: `""` | `MaxKernel`: `""` | `Enabled`: `true`

### 3.2 `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82`

* **`boot-args`**（String）：追加 **`itlwm_cc=CN`**（用于请求中国区监管域，尽早解锁 5GHz 主动扫描信道；暂不加 `-itlawdl`）。
* **`bluetoothExternalDongleFailed`**（Data / Hex）：`00`（Base64: `AA==`）
* **`bluetoothInternalControllerInfo`**（Data / Hex）：`0000000000000000000000000000`（14 字节全 `00`，Base64: `AAAAAAAAAAAAAAAAAAA=`）

### 3.3 `NVRAM -> Delete -> 7C436110-AB2A-4BBB-A880-FE41995C9F82`

* 确保包含以下 3 个键以便每次引导强制写入生效：
  * `boot-args`
  * `bluetoothExternalDongleFailed`
  * `bluetoothInternalControllerInfo`

---

## 4. 文档与补丁路径

| 类型 | 完整绝对路径 | 说明 |
| --- | --- | --- |
| 本项目状态汇总 | `/Users/yuanshuai/Desktop/BE200-WIFI/STATUS.md` | 本文件，供总仓 README 状态表与汇总脚本读取 |
| 多 SSID 隐藏扫描源码补丁 | `/Users/yuanshuai/Desktop/BE200-WIFI/patches/0001-wcl-iwx-multi-ssid-hidden-scan.patch` | 基于 `Ersiter/Eric-AirportItlwm@f821a0a2`，修改 `WCL.hpp`、`WCL.cpp`、`ieee80211_var.h`、`ItlIwxApi86.cpp`、`ItlIwx.cpp` |
| RSN IE OUI C++ 生命周期修复补丁 | `/Users/yuanshuai/Desktop/BE200-WIFI/patches/0002-net80211-fix-oui-cpp-lifetime-ub.patch` | 修复 `ieee80211.h` 中 4 个 OUI 宏在 C++ 编译下的悬空指针 UB（解决随身 Wi-Fi 关联 `status=40`） |
| Eric-BlueToolFixup 2.7.5 说明 | `/Users/yuanshuai/Desktop/BE200-WIFI/BT-Update/BlueToolFixup-2.7.5/README.txt` | `BlueToolFixup 2.7.5` 安装与 A2DP/BLE 修复说明 |
| Test-20261116 说明文档 | `/Users/yuanshuai/Desktop/BE200-WIFI/Test-20261116/README.txt` | `Eric-AirportItlwm` 参数与诊断脚本使用说明参考 |
