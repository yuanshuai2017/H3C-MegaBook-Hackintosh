# LNLUSB4

**English** | [简体中文](README_CN.md)

Native macOS Software Connection Manager (SW CM) kernel extension for **Intel Lunar Lake-M** integrated Thunderbolt 4 / USB4 Native Host Interface (`8086:a833` / `8086:a834`).

Developed and verified on **H3C MegaBook 14** (`Intel Core Ultra 5 228V`, macOS 26.7.3 Tahoe, OpenCore 1.0.8).

## Features

- **Native Lunar Lake USB4 SW CM Bring-up** — No DSDT/SSDT `XOSI` edits required:
  - Evaluates `TDM0._PS0`, Platform-Wide `\_SB._OSC`, and USB4 `\_SB._OSC` (`ctrl = 0x0f`)
  - Configures `ForcePower` (`VS_CAP_22`), `LTR` (`VS_CAP_15`), and Control Ring 0 DMA + MSI interrupts
- **40 Gbps Dual-Lane Bonding & Bidirectional PCIe Tunneling**:
  - Automatically unlocks downstream lanes, enables Gen3 x2 Dual-Lane Bonding (`40 Gb/s`), and builds `HopID = 8` bidirectional PCIe tunnels on both Type-C ports (`TRP0@7` `8086:a84e` & `TRP1@7,1` `8086:a84f`)
  - Drives external USB4 NVMe enclosures (e.g. ASMedia `ASM2464PD` `174c:2463`) natively via `IONVMeController` (`PCIe Gen3 x4`, `8.0 GT/s`, TRIM & S.M.A.R.T.)
- **Hot-Plug, Port-Swap & Cold-Boot Recovery**:
  - Automatic empty-TRP `Subordinate Bus` shrinking to prevent `IOPCIFamily` bus collisions across port swaps
  - USB4 §6.9 Downstream Port Reset (`PORT_CS_19.DPR`) on shutdown/sleep and boot-time `CLd` recovery + pre-boot PCIe tunnel adoption (cold-boot / reboot works without replugging)
- **S0ix Sleep / Wake Lifecycle**:
  - Cleanly tears down tunnels, stops Control Ring 0, and drops `ForcePower` before sleep; restores SW CM and re-enumerates devices on wake
- **Native macOS System Information (`SPThunderboltDataType`)**:
  - Publishes native `IOThunderboltController` / `IOThunderboltSwitchUSB4` / `IOThunderboltPort` topology without triggering `IOThunderboltFamily` conflicts
- **Kill Switch**:
  - Add `-lnlusb4_off` to `boot-args` to disable loading in an emergency

## Build

Requires Xcode Command Line Tools (`macOS SDK` with `Kernel.framework`).

```bash
make clean && make
```

The built kext is placed at `build/LNLUSB4.kext`.

## Installation (OpenCore)

1. Copy `build/LNLUSB4.kext` into `EFI/OC/Kexts/LNLUSB4.kext`.
2. Add an entry for `LNLUSB4.kext` under `Kernel -> Add` in `EFI/OC/config.plist`.
3. Do **not** install into `/Library/Extensions` or load via `kmutil load` / AuxKC.

## Architecture Overview

| File | Role |
| --- | --- |
| `USB4Regs.hpp` | Lunar Lake NHI MMIO/PCI config registers, USB4 Router/Port/Lane/PCIe config space definitions, CRC-32C & Hop builders |
| `LNLUSB4.hpp` / `LNLUSB4.cpp` | Core `IOService` driver: ACPI `_PS0`/`_OSC`, Control Ring 0, Host/Downstream Router CM, Lane Bonding, PCIe Tunneling, Hot-Plug, DPR Recovery, S0ix PM |
| `TBReportNodes.hpp` / `TBReportNodes.cpp` | Lightweight `IOThunderbolt*` reporting classes for macOS `SPThunderboltReporter` |
| `LNLUSB4_info.c` / `Info.plist` | Kext module entry metadata and PCI match dictionary (`0xa8338086`, `0xa8348086`) |
| `STATUS.md` | Detailed hardware bring-up log and EFI sync notes |

## Current Scope & Limitations

- Verified protocols: USB4 link management, 40 Gbps dual-lane bonding, single-depth (`Depth = 1`) PCIe tunneling, hot-plug/swap, cold-boot/reboot without replugging, S0ix wake, and native System Information reporting.
- Not yet implemented: USB4 internal DisplayPort tunneling (Type-C DP Alt Mode works independently), USB4 XDomain (Thunderbolt Networking), and multi-hop daisy chains (`Depth >= 2`).
