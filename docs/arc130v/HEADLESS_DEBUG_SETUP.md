# Arc 130V (`8086:64A0`) macOS 26.7.3 无显示 / 黑屏盲测与日志采集配置指南

> **适用环境**：H3C MEGABOOK 14（Intel Core Ultra 5 228V / Arc 130V `8086:64A0`）、macOS 26.7.3 Tahoe（XNU `25.6.0`，安装在外置 USB SSD，已开启自动登录 `yuanshuai`）、Windows 双系统（已安装 Paragon APFS for Windows）。
>
> **目标**：趁当前 UEFI GOP 能够正常亮屏进入 macOS 桌面，一次性配置好 **SSH / VNC 盲控通道 + 开机黑盒自动落盘日志 + Panic/回滚闭环**。配完后，即使后续开发阶段出现黑屏、`WindowServer` 崩溃或内核卡死，也能迅速定位并秒回滚。

---

## 0. 先明确什么时候会“无显示”

- **M0 / M1 / M2 阶段（探针、内核 GuC 执行、离屏 Vulkan/Metal）**：正常情况下**不会黑屏**。驱动使用独立 `IOMatchCategory`，完全不碰显示寄存器，UEFI GOP 会继续点亮 `2880×1800` 桌面。
- **真正可能黑屏的场景**：
  1. **M3 接管显示 / WindowServer 阶段**：系统还活着，但本地 eDP 黑屏或画面卡住 → 靠 **SSH / VNC** 盲连排查；
  2. **Kernel Panic**：系统崩了 → 靠 **`keepsym=1` + 安全启动进一次正常 macOS 让 `DumpPanic` 落盘**；
  3. **硬死机（Hard Hang）**：CPU 锁死 → 靠 **驱动内置 Watchdog 主动 Panic** 或临时 **NVRAM 面包屑**；
  4. **无第二台设备盲测**：靠 **开机 `LaunchDaemon` 自动导出纯文本日志**，切回 Windows 挂载 APFS 直接读取。

---

## 第 1 步：打开远程登录（SSH）和屏幕共享（VNC）

> macOS 26 下用终端开远程登录会被“完全磁盘访问权限”拦截，直接在图形界面打开最省事。

1. 打开 **系统设置 → 通用 → 共享**；
2. 打开 **远程登录（Remote Login）**：
   - 点击右侧 `i` 图标；
   - **允许访问的用户** 选择 `所有用户`（或单独添加 `yuanshuai`）；
   - 打开 **允许远程用户拥有完全磁盘访问权限**（确保黑屏 SSH 进来后可直接读日志、运行 `kmutil` 等）；
3. 打开 **屏幕共享（Screen Sharing）**：
   - 点击右侧 `i` 图标 → **电脑设置** → 勾选 **VNC 显示程序可以使用密码控制屏幕**；
   - 设置一个简单好记的 VNC 密码（方便手机或另一台电脑在黑屏时查看 `WindowServer` 渲染状态）。

---

## 第 2 步：固定 `.local` 主机名 + 禁止插电自动休眠

在 macOS 打开 **终端（Terminal）**，逐行执行：

```bash
# 1. 把本地主机名改成简短好记的 arc130v（局域网直接连 arc130v.local，不怕 DHCP 改 IP）
sudo scutil --set LocalHostName arc130v
sudo scutil --set HostName arc130v
sudo scutil --set ComputerName arc130v

# 2. 插电源时禁止整机睡眠，防止黑屏调试时 SSH 自动断线
sudo pmset -c sleep 0 disksleep 0 womp 1

# 3. 本机自测 SSH 和 .local 解析是否正常（输入登录密码，看到终端提示符后输入 exit 退出）
ssh yuanshuai@arc130v.local
```

---

## 第 3 步：查看网卡 MAC / IP 并固定 IP（强烈建议）

> **硬件建议**：如果手头有 **USB-C 转千兆有线网卡**（如 RTL8153 / AX88179，macOS 原生免驱），强烈优先用有线网卡做调试通道。它不依赖用户态 Wi-Fi 工具（如 HeliPort），哪怕 `WindowServer` 崩溃卡在登录界面前，内核层也能直接拉起网络供 SSH 连入。

在 macOS 终端查看所有网卡与 MAC 地址：

```bash
networksetup -listallhardwareports
```

记下目标网卡的 **Device**（例如 `en4` 或 `en0`）与 **Ethernet Address（MAC 地址）**，查询当前 IP：

```bash
ipconfig getifaddr en0   # 将 en0 替换为上面看到的实际设备名（如 en4）
```

**二选一固定 IP（推荐方式 A）：**

- **方式 A（推荐，路由器静态绑定）**：
  - 登录路由器管理后台 → 找到 **DHCP 静态地址分配 / IP 与 MAC 绑定**；
  - 将上述 MAC 地址固定绑定到一个局域网 IP（如 `192.168.1.188`）。
- **方式 B（macOS 本机手动静态 IP）**：
  - 打开 **系统设置 → 网络 → 对应网卡 → 详细信息 → TCP/IP**；
  - 将“配置 IPv4”改为 **手动**，填入固定 IP、子网掩码（通常 `255.255.255.0`）和路由器网关地址。

---

## 第 4 步：从手机或另一台电脑验证 SSH 与 VNC 连通

确保测试设备与笔记本连在**同一个局域网**下：

1. **验证 SSH**：
   - **手机端**：安装 Termius（iOS/Android）或 Blink / JuiceSSH；
   - **另一台电脑（Windows/macOS/Linux）**：打开 PowerShell / 终端执行：
     ```bash
     ssh yuanshuai@arc130v.local
     # 若某些环境解析不到 .local，则改用第 3 步固定的 IP：
     ssh yuanshuai@192.168.1.188
     ```
   - 登录后执行 `uname -a`，看到 `Darwin ... 25.6.0` 即表示黑屏盲控通道就绪。
2. **验证 VNC（黑屏看桌面）**：
   - 在手机或另一台电脑安装 **RealVNC Viewer**，连接 `arc130v.local:5900`（或 `192.168.1.188:5900`），输入第 1 步设置的 VNC 密码。
3. **（可选）规避 Windows/macOS 双系统同 IP 指纹冲突**：
   - 在另一台电脑的 `~/.ssh/config` 中添加：
     ```text
     Host arc130v
         HostName arc130v.local
         User yuanshuai
         StrictHostKeyChecking no
         UserKnownHostsFile /dev/null
     ```
   - 以后直接运行 `ssh arc130v` 即可连接。

---

## 第 5 步：部署“单机黑盒”开机自动落盘日志脚本

> **为什么要做这一步？**
> macOS 的内核 `IOLog` / `os_log` 存在 `/private/var/db/diagnostics/` 下的二进制 `.tracev3` 文件里，**切回 Windows 挂载 APFS 直接翻 `/private/var/log/system.log` 是看不到内核日志的**。
>
> 下面的 `LaunchDaemon` 会在每次开机 20 秒后自动把驱动日志、`sysctl`、`ioreg` 和最近 Panic 报告导出为纯文本，保存到 `/Users/Shared/arc130v_logs/`（Windows 下挂载 APFS Data 卷即可直接读取）。

在 macOS 终端依次执行以下两段命令：

### 5.1 创建日志目录和采集脚本

```bash
sudo mkdir -p /Users/Shared/arc130v_logs /usr/local/bin

sudo tee /usr/local/bin/arc130v-autolog.sh > /dev/null <<'EOF'
#!/bin/bash
sleep 20
TS=$(date +%Y%m%d_%H%M%S)
OUT="/Users/Shared/arc130v_logs/boot_${TS}"
mkdir -p "$OUT"

{
  echo "=== DATE ==="
  date
  echo "=== UNAME ==="
  uname -a
  echo "=== BOOT ARGS ==="
  nvram boot-args 2>&1
  echo "=== KEXTSTAT (3rd party) ==="
  kextstat | grep -v com.apple
  echo "=== SYSCTL ARC130V / XEPROBE / INTELXE ==="
  sysctl debug.arc130v debug.xeprobe debug.intelxe 2>&1
} > "$OUT/summary.txt"

# 导出最近 5 分钟内核与显卡驱动统一日志为纯文本
/usr/bin/log show --style syslog --last 5m \
  --predicate 'eventMessage CONTAINS "[Arc130V]" OR eventMessage CONTAINS "Arc130V" OR eventMessage CONTAINS "XeProbe" OR eventMessage CONTAINS "IntelXe" OR eventMessage CONTAINS "NMIntelFB" OR eventMessage CONTAINS "NMXAccel"' \
  > "$OUT/kernel_driver_log.txt" 2>&1

# 导出显卡 PCI IORegistry 节点
/usr/sbin/ioreg -r -c IOPCIDevice -l | grep -A 60 -E "GFX0|64a0|Arc130V|XeProbe|IntelXe" \
  > "$OUT/ioreg_gpu.txt" 2>&1

# 拷贝最近 3 份 Kernel Panic 报告（如有）
ls -t /Library/Logs/DiagnosticReports/Kernel-*.panic /Library/Logs/DiagnosticReports/panic-full-*.ips 2>/dev/null \
  | head -n 3 | xargs -I{} cp "{}" "$OUT/" 2>/dev/null

chmod -R a+rX "$OUT"
sync
EOF

sudo chmod +x /usr/local/bin/arc130v-autolog.sh
```

### 5.2 注册开机自启 LaunchDaemon

```bash
sudo tee /Library/LaunchDaemons/com.arc130v.autolog.plist > /dev/null <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.arc130v.autolog</string>
    <key>ProgramArguments</key>
    <array>
        <string>/usr/local/bin/arc130v-autolog.sh</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/Users/Shared/arc130v_logs/daemon.out</string>
    <key>StandardErrorPath</key>
    <string>/Users/Shared/arc130v_logs/daemon.err</string>
</dict>
</plist>
EOF

sudo chown root:wheel /Library/LaunchDaemons/com.arc130v.autolog.plist
sudo chmod 644 /Library/LaunchDaemons/com.arc130v.autolog.plist
sudo launchctl bootstrap system /Library/LaunchDaemons/com.arc130v.autolog.plist
```

### 5.3 立刻验证是否生效

等待约 25 秒后执行：

```bash
ls -la /Users/Shared/arc130v_logs/
cat /Users/Shared/arc130v_logs/boot_*/summary.txt
```

看到新生成的 `boot_YYYYMMDD_HHMMSS` 目录和完整的 `summary.txt` / `ioreg_gpu.txt` 即配置成功。

---

## 第 6 步：OpenCore 调试项检查清单（上驱动测试前确认）

改动 `EFI\OC\config.plist` 前务必保留无显卡备份（如 `backup_20261201_rapidssdt`），并确认以下配置：

| 配置路径 | 建议值 | 作用 |
| :--- | :--- | :--- |
| `NVRAM -> Add -> 7C436110-AB2A-4BBB-A880-FE41995C9F82 -> boot-args` | 加入 `keepsym=1` | 保证 Kernel Panic 堆栈打印完整函数符号名（盲测时不建议加 `debug=0x100`，避免 panic 死等不重启） |
| `NVRAM -> Delete -> 7C436110-AB2A-4BBB-A880-FE41995C9F82` | 加入 `boot-args` | 清除 NVRAM 残留参数（如旧的 `-igfxvesa`） |
| `Misc -> Debug -> Target` | `67` | 将 OpenCore 早期日志落盘至 ESP 根目录 `opencore-*.txt`，用于排查 kext 未解析符号/拒载问题 |

---

## 第 7 步：黑屏 / Panic / 硬死机标准排查 SOP

### 情况 A：黑屏但系统活着（最常见）
1. 手机或另一台电脑执行 `ssh yuanshuai@arc130v.local`；
2. 实时查看日志：`log stream --predicate 'eventMessage CONTAINS "[Arc130V]" OR eventMessage CONTAINS "IntelXe"'`；
3. 或直接等待 40 秒让黑盒脚本自动落盘，关机切 Windows 挂载 APFS 查看 `F:\Users\Shared\arc130v_logs\boot_*\`。

### 情况 B：发生 Kernel Panic
> **重要机制**：macOS 在 Panic 瞬间只把堆栈压入 NVRAM（`AAPL,panic-info`），**不会立刻写入 APFS**！必须下一次成功进入正常 macOS，后台 `DumpPanic` 才会生成 `/Library/Logs/DiagnosticReports/Kernel-*.panic`。

1. 强制关机 → 进 Windows；
2. 在外置盘 `EFI\OC\config.plist` 禁用测试 kext（或添加驱动急停参数 `-arc130v_off` / `-arc130v_nofb`）；
3. **重启安全进入一次正常的 macOS（亮屏进桌面等 25 秒）**；
4. `DumpPanic` 自动生成 `.panic` 报告，同时黑盒脚本会将其一并拷贝至 `/Users/Shared/arc130v_logs/boot_*/`；
5. 直接在 macOS 或切回 Windows 挂载 APFS 取出日志分析。

### 情况 C：M3 阶段 AuxKC 驱动黑屏救砖铁律
- 进入 `/Library/Extensions` + `AuxiliaryKernelExtensions.kc` 的显示/加速 kext（如 `IntelXeFB` / `NMXAccel`）**不受 OpenCore Kexts 列表开关控制**；
- 我们自己编译的所有 kext 都会在 `probe()`/`start()` 第一行检查 **`-arc130v_off` / `-arc130v_nofb` / `-arc130v_noaccel`** 和安全模式 **`-x`**；
- 一旦黑屏，切 Windows 只需在 `EFI\OC\config.plist` 的 `boot-args` 里加上 `-arc130v_off`，重启即可 1 秒跳过自定义驱动恢复正常画面。
