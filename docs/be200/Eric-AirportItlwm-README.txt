Eric-AirportItlwm 测试版 · deef570 · macOS 26 Tahoe（Debug）
Eric-AirportItlwm test build · deef570 · macOS 26 Tahoe (Debug)

中文

适用于所有 Intel 无线网卡（BE200/BE201、AX200/201/210/211、9260/9560 等），同一个驱动。

安装
1. 把 AirportItlwm.kext 放进 EFI/OC/Kexts 并在 config.plist 的 Kernel -> Add 启用。原来的文件名不同就改 BundlePath。不要同时加载别的 AirportItlwm 或 itlwm，并保留原来的 EFI 以便回退。
2. BlueToolFixup.kext 换成包里这个（只留一个，Lilu 在它前面）。
3. 原有启动参数不用动。想试 AirDrop 就再加 -itlawdl。

启动参数
-itlawdl：开启 AirDrop，所有网卡都用这一个，不加就是普通 Wi-Fi。
-itlawdllegacyba：只对 AX200/201/210/211 有用的对比选项，先只加 -itlawdl 测一轮，再加它比较速度。
itlwm_he=0：关闭 HE/EHT（默认开启），Wi-Fi 异常时拿来对比。
-btlfxnointel：关闭 BlueToolFixup 里的 Intel 蓝牙补丁（默认开启）。

反馈
1. 先确认普通 Wi-Fi 正常。
2. 出问题（掉线、固件崩溃）：重启之前运行 Collect-WiFi-Community.command，把生成的 WiFiCommunity-*.tar.gz 发回。
3. 测 AirDrop：运行 Collect-AWDL-ABI.command 一次；运行 Collect-AirDrop.command 后从 iPhone 发文件到 Mac、再从 Mac 发回（几 MB 以上），结束后回终端按回车；把 AirDrop-*.tar.gz 和 ABI 报告发回。
4. 请写明：网卡型号、macOS 版本、路由器和频段、iPhone 型号、哪个方向成功或失败、大概速度、用了哪些参数。归档里有 SSID、MAC、IP，发之前可先看一眼。
5. 出问题时去掉 -itlawdl 即回到普通 Wi-Fi，崩溃日志在 /Library/Logs/DiagnosticReports，请一并发来。

AirDrop 是实验功能。Sequoia 请用单独的 Sequoia 构建。

English

One driver for every Intel Wi-Fi card (BE200/BE201, AX200/201/210/211, 9260/9560 and others).

Install
1. Put AirportItlwm.kext into EFI/OC/Kexts and enable it under Kernel -> Add in config.plist. If your old file has another name, change the BundlePath. Do not load another AirportItlwm or itlwm, and keep your old EFI so you can go back.
2. Replace BlueToolFixup.kext with the one here (only one, after Lilu).
3. Keep your existing boot-args. To try AirDrop, add -itlawdl.

Boot arguments
-itlawdl: turns AirDrop on, for every card. Without it you get plain Wi-Fi.
-itlawdllegacyba: a comparison option for AX200/201/210/211 only. Test once with just -itlawdl, then once with this added, and compare speed.
itlwm_he=0: turns HE/EHT off (on by default); use it to compare if Wi-Fi misbehaves.
-btlfxnointel: turns off the Intel Bluetooth patches in BlueToolFixup (on by default).

Feedback
1. Check that ordinary Wi-Fi works first.
2. If Wi-Fi drops or the firmware crashes: run Collect-WiFi-Community.command before you reboot and send the WiFiCommunity-*.tar.gz.
3. To test AirDrop: run Collect-AWDL-ABI.command once; run Collect-AirDrop.command, then send a file iPhone to Mac and Mac to iPhone (a few MB or more) and press Enter in the terminal when done; send back the AirDrop-*.tar.gz and the ABI report.
4. Please include: card model, macOS version, router and band, iPhone model, which direction worked or failed, rough speed, and the arguments you used. The archives contain your SSID, MAC and IP addresses; look through them first.
5. If something breaks, remove -itlawdl to get plain Wi-Fi back, and send the crash logs from /Library/Logs/DiagnosticReports too.

AirDrop is experimental. For Sequoia use the separate Sequoia build.
