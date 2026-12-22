# H3C MegaBook 14 Hackintosh

**English** | [简体中文](README_CN.md)

> OpenCore EFI, custom kexts, scripts, and documentation for **macOS 26.7.3 Tahoe** on **H3C MegaBook 14 (Intel Core Ultra 5 228V / Arc 130V Lunar Lake)**.
>
> ⚠️ **Before Booting**: [`EFI/OC/config.plist`](EFI/OC/config.plist) contains sanitized placeholder SMBIOS values. Generate your own `MacBookPro16,2` serial, MLB, UUID, and ROM with GenSMBIOS, and test on a **USB drive EFI** first.

---

## 1. System & Driver Versions

| Item | Specification / Version |
|---|---|
| **Laptop** | H3C MegaBook 14 (`SU V2.0`, Insyde BIOS `V500R001B01D019`) |
| **CPU / RAM** | Intel Core Ultra 5 228V (Lunar Lake `0xBD`, 4P+4LP-E) / 32 GB LPDDR5X-8533 |
| **OS & Bootloader** | macOS 26.7.3 Tahoe (`Darwin 25.6.0`) · OpenCore `1.0.9` (RELEASE) · SMBIOS `MacBookPro16,2` |
| **Core Drivers** | `IntelXe` / `NMXAccel` `0.1.7` · `IntelXeFB` (`d28bed6` / `bafb99f` `kMaxBProg=512` + `rotate v8`) · `HybridPM` `0.1.10` · `AppleALC` `1.9.9` (`bf1d168`) + `SimpleHDA` `1.0.2` · `VoodooUSBPTP` `2.0.0` · `LnlI2CSensors` `v6` · `LnlI2CTouch` `v5.1` · `OpenUSB4` `0.8.0` · `S0ixStandby` `0.6.22` |

## 2. Hardware & Implemented Features

| Subsystem | Hardware | Status & Features |
|---|---|---|
| **CPU Power** | Core Ultra 5 228V | ✅ Per-core autonomous HWP, AC/Battery auto-profile (`epp=64/96`), idle `NPU0` / `OSE0(ISH)` `D3hot` power-gating |
| **iGPU & Media** | Intel Arc 130V (`8086:64a0`) | ✅ Metal 3 acceleration (16 GB unified VRAM + Flat-CCS, MotionMark `1335`), H.264/HEVC/AV1/VP9 hardware decode (incl. Safari 4K) + HEVC encode |
| **Internal Display** | 14" `2880×1800 @ 120Hz` OLED | ✅ `120/60 Hz` HiDPI, native `AppleBacklightDisplay` linear brightness + full wake restore (`dsyp`), 4-way rotation (`0°/90°/180°/270°` + portrait 2× HiDPI), DMC/DC6 (`4.0 W` idle) |
| **External Display** | Type-C DP Alt Mode | ✅ `60–200 Hz` native Retina icon HiDPI (`kMaxBProg=512`, verified `2560×1440@60–200Hz` / `1920×1080@75Hz`), cold/warm dock boot, hot-plug, dual-display DC9 sleep/wake |
| **Sleep & Wake** | Intel S0 Deep Idle | ✅ `S0i2.1 + DC9 + GFX0/TDM0 D3hot`, `~1.0 W` sleep (`< 2%/h`, `SLP_S0 99.5%–99.98%` incl. TB4 hot-unplug), lid sleep, `221 ms` wake, single-press power-button sleep & wake-debounce (`NTIR`) |
| **Sensors & Touch** | `BMI323` / `CM3218` / `GXTP7386` | ✅ Auto-rotation + native macOS Auto-Brightness (`v6` tunable `als_scale=3` / `als_min_lux=2` / `als_max_lux=600` clamp prevents blackout); 10-point touch + 4096-level stylus (iPad 1-finger scroll + 2–5 finger gestures); [`MegaBookSensors.app`](kexts-and-tools/tools/MegaBookSensors.app) |
| **Audio** | Intel LNL + Realtek ALC897 | ✅ Quad speakers + internal mic (Layout `26` factory APO EQ + anti-pop EAPD & S0ix `Idle`/`Active` wake restore + `-s0ixd3` boot-race `D3hot → D0` rescue) |
| **Keyboard / Trackpad** | Magnetic USB Keyboard (`0x1c4f:0x0086`) | ✅ `VoodooUSBPTP v2.0.0` 4-finger gestures + top-row media keys + side volume keys (direct `IOUSBHostInterface` attach) |
| **Wi-Fi & Bluetooth** | Intel Wi-Fi 7 BE200 | ✅ Native macOS Wi-Fi menu (5GHz 867 Mbps) + Bluetooth `2.4.0` working |
| **USB / TB4 / Battery** | Dual Type-C USB4 (`8086:a833`) / LNL XHCI | ✅ **`OpenUSB4.kext` v0.8.0** (renamed from `LNLUSB4`, unified Intel 11th Gen–Panther Lake table + downstream `NOTIFY_ACK` storm fix) dual-port **40 Gbps PCIe tunneling** (`1802 MB/s` read), hot-plug, **cold/warm boot without replug**, **pure MSI low-power mode**, **full S0ix `TDM0` `D3` + hot-unplug `TRP` LTR reset** & System Info reporting; USB & battery working |

<details>
<summary>📸 <b>Screenshots (About This Mac / Arc 130V / 120Hz HiDPI / Thunderbolt 4)</b></summary>
<br>
<table>
  <tr>
    <td align="center"><img src="docs/images/01-about-videoproc.jpg" width="420" alt="About This Mac & VideoProc"/><br><sub>About This Mac & VideoToolbox H.264/HEVC</sub></td>
    <td align="center"><img src="docs/images/02-system-info-arc130v.jpg" width="420" alt="System Information Arc 130V"/><br><sub>Arc 130V Metal 3 & 16 GB VRAM</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/03-display-120hz-brightness.jpg" width="420" alt="Display 120Hz HiDPI"/><br><sub>macOS Display Settings (120Hz & HiDPI)</sub></td>
    <td align="center"><img src="docs/images/05-thunderbolt-usb4.png" width="420" alt="Thunderbolt / USB4 40 Gb/s"/><br><sub>Thunderbolt / USB4 (40 Gb/s Native Tree)</sub></td>
  </tr>
</table>
</details>

## 3. Pending Items & Limitations

1. **Deeper `S0i2.2` Idle**: Gated by native `AppleIntelICLUSBXHCI` (`TDM0` is now managed by `OpenUSB4`); `S0i2.1 + DC9` (`~1.0 W`) is finalized for daily use.
2. **Validation & Extensions**: Extra top-row key mappings (`F1`/`F11`/`F12`/lightning), and optional USB4 DP tunneling / XDomain / daisy-chaining (`Depth >= 2`; physical Type-C DP Alt Mode is unaffected).
3. **Continuity**: AirDrop / AWDL is not supported by `AirportItlwm`.

## 4. Quick Start

1. **Configure SMBIOS & Boot**: Copy [`EFI/`](EFI/) to a USB/ESP partition and populate your own `MacBookPro16,2` `SystemSerialNumber`, `MLB`, `SystemUUID`, and `ROM` in [`EFI/OC/config.plist`](EFI/OC/config.plist) using GenSMBIOS.
2. **Install Graphics & Display Stack**: Fetch/build the `139 MB` `libLLVM.dylib` and pack `payload.tar` per [`kexts-and-tools/README.md`](kexts-and-tools/README.md), then run inside macOS:
   ```bash
   sudo sh scripts/arc130v/install_lnl_ui.sh
   sudo sh scripts/arc130v/one-key-hidpi.sh --on
   ```
   For rotation, portrait 2× HiDPI, sensors, and touchscreen controls, see [`kexts-and-tools/tools/MegaBookSensors.app`](kexts-and-tools/tools/MegaBookSensors.app), [`scripts/sensors/`](scripts/sensors/), and [`docs/sensors/PROGRESS-sensors-and-rotation.md`](docs/sensors/PROGRESS-sensors-and-rotation.md).
3. **Restore Onboard Audio**: Install [`kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg`](kexts-and-tools/SimpleHDA-HAL-1.0.2.pkg) and reboot.
4. **Verify**: Keep core `boot-args` (`tlbto_us=0`, `-xcpm_ipi`, `-intelxe_allow_lnl`, `-intelxefb_pipeb nmxheads=1`) intact; optionally run `sh scripts/arc130v/test_ui_accel.sh`, `sh scripts/arc130v/test_lnl_media.sh`, and `sh scripts/test_hybridpm.sh`.

## 5. Repository Layout, Source Repos & Docs

- **Layout**: [`EFI/`](EFI/) (OpenCore & kernel kexts) · [`kexts-and-tools/`](kexts-and-tools/) (`/Library` payloads, HAL pkg, tools) · [`scripts/`](scripts/) (install & diagnostic scripts) · [`docs/`](docs/) (subsystem docs & patches)
- **GPU & HybridPM**: [`yuanshuai2017/intel-gpu-macos-driver`](https://github.com/yuanshuai2017/intel-gpu-macos-driver) (upstream: [`yusufklncc/intel-gpu-macos-driver`](https://github.com/yusufklncc/intel-gpu-macos-driver); branches: `lnl-130v-typec-display` / `lnl-130v-rotate-backlight` / `lnl-130v-hybridpm-auto`) · [`yuanshuai2017/universal-macos-hidpi`](https://github.com/yuanshuai2017/universal-macos-hidpi) — [`docs/arc130v/STATUS.md`](docs/arc130v/STATUS.md) · [`PLAN.md`](docs/arc130v/PLAN.md)
- **Sensors, Touch & Rotation**: [`yuanshuai2017/LnlI2CSensors-macOS`](https://github.com/yuanshuai2017/LnlI2CSensors-macOS) — [`docs/sensors/PROGRESS-sensors-and-rotation.md`](docs/sensors/PROGRESS-sensors-and-rotation.md)
- **S0 Deep Idle Sleep**: [`docs/sleep/STATUS.md`](docs/sleep/STATUS.md) · [`docs/sleep/acpi/`](docs/sleep/acpi/)
- **Thunderbolt 4 / USB4**: [`yuanshuai2017/OpenUSB4`](https://github.com/yuanshuai2017/OpenUSB4) — [`docs/thunderbolt/STATUS.md`](docs/thunderbolt/STATUS.md) · [`kexts-and-tools/OpenUSB4-src/`](kexts-and-tools/OpenUSB4-src/)
- **Onboard Audio (ALC897)**: [`yuanshuai2017/AppleALC`](https://github.com/yuanshuai2017/AppleALC) — [`docs/AUDIO_ALC897_LNL.md`](docs/AUDIO_ALC897_LNL.md)
- **Keyboard & Trackpad**: [`yuanshuai2017/VoodooUSBPTP`](https://github.com/yuanshuai2017/VoodooUSBPTP) — [`docs/VoodooUSBPTP.md`](docs/VoodooUSBPTP.md) · [`VoodooUSBPTP_CN.md`](docs/VoodooUSBPTP_CN.md)
- **BE200 Wi-Fi 7 & Bluetooth**: [`Ersiter/Eric-AirportItlwm`](https://github.com/Ersiter/Eric-AirportItlwm) — [`docs/be200/STATUS.md`](docs/be200/STATUS.md)
- **Credits**: [Acidanthera](https://github.com/acidanthera) · `S0ixStandby` · `SimpleHDA`
