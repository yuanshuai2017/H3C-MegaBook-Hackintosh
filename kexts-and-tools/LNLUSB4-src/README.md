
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
  - Drives external USB4 NVMe enclosures (e.g. ASMedia `ASM2464PD` `174c:2463`) natively via `IONVMeController` (`PCIe Gen3 x4`, `8.0 GT/s`, TRIM & S.M.A.R.T.), verified up to **`1802.3 MB/s`** raw sequential read (`QD=16`, `256 KiB` blocks) on a 128 GB OEM SK hynix NVMe SSD
- **Hot-Plug, Port-Swap & Cold-Boot Recovery**:
  - Automatic empty-TRP `Subordinate Bus` shrinking to prevent `IOPCIFamily` bus collisions across port swaps
  - USB4 §6.9 Downstream Port Reset (`PORT_CS_19.DPR`) on shutdown/sleep and boot-time `CLd` recovery + pre-boot PCIe tunnel adoption (cold-boot / reboot works without replugging)
- **Pure MSI Event-Driven Power Optimization & S0ix Sleep / Wake**:
  - Hardware-level RX0 interrupt masking around synchronous config accesses eliminates spurious MSIs (`0` steady-state spurious IRQs)
  - Adaptive two-phase timer drops continuous 2 s polling after boot/wake settlement (`event_driven_idle`: 60 s zero-DMA pure-RAM check; `event_driven_active`: 30 s zero-MSI safety watchdog)
  - Full S0ix deep-idle compliance: registers `enablePCIPowerManagement(kPCIPMCSPowerStateD3)`, tears down tunnels, stops Control Ring 0, drops `ForcePower`, transitions `00:0d.2` to `D3hot` (`PMCSR = 0x000b`), and evaluates `TDM0._PS3` before sleep; restores `D0` + `TDM0._PS0` + `TRP0/1` `DevCtl2.LTR_EN` on wake, and resets stale `TRP0/1` LTR (`DevCtl2.LTR_EN` pulse + lossless `D3hot -> D0` bounce) on hot-unplug so PMC `0x1ba8` never stays latched (verified **`99.7%`–`99.9%` `SLP_S0` residency** on cold sleep AND **`97.5%+` / `99.5%` halt-window** after dual-port hot-unplug with `S0ixStandby`)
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

## Porting to Other Platforms

95% of `LNLUSB4` (ACPI `_PS0`/`_OSC` handoff, Control Ring 0 DMA, USB4 Router/Port/Lane state machine, 40 Gbps Lane Bonding, PCIe tunneling, DPR recovery, and `SPThunderboltReporter` nodes) follows standard USB4 / Intel NHI specifications and can be reused directly.

### 1. Other Intel Lunar Lake-M Laptops (Core Ultra Series 2)

- **Works out of the box** — `Info.plist` already matches both Lunar Lake NHI controllers (`8086:a833`, `8086:a834`), `discoverTRPBridges()` covers all 4 Thunderbolt Root Ports (`8086:a84e`–`8086:a851`), and ACPI `_PS0`/`_OSC` lookup is dynamic with no hardcoded DSDT paths.

### 2. Other Intel Integrated USB4 / TB4 Generations (Tiger Lake / Alder Lake / Raptor Lake / Meteor Lake / Arrow Lake)

Only **two PCI ID locations** need to be updated (plus an optional cosmetic name):

1. **`Info.plist` (`IOPCIMatch`)**: Add your platform's NHI PCI ID (`0x<DID>8086`), for example:
   - Tiger Lake: `0x9a1b8086`, `0x9a1d8086`
   - Alder Lake: `0x463e8086`, `0x466d8086`
   - Raptor Lake: `0xa73e8086`, `0xa76d8086`
   - Meteor Lake: `0x7ec28086`, `0x7ec38086`
   - Arrow Lake: `0x77208086`, `0x77218086` (check your own `ioreg`/`lspci` for class `0c0340`)
2. **`LNLUSB4.cpp` (`discoverTRPBridges()`)**: Map each NHI Device ID to its paired Thunderbolt PCIe Root Port (`TRP0`–`TRP3`) Device IDs (used for empty-TRP `Subordinate Bus` shrinking across port swaps and pre-boot PCIe tunnel adoption).
3. **`TBReportNodes.cpp` (`tbLookupModelName()`)** *(optional)*: Add your Host Router's `VID:DID` display name if you want a custom label in System Information.

### 3. AMD Ryzen USB4 (6000 / 7000 / 8000 / AI 300 Series)

- Add the AMD USB4 NHI PCI ID (`1022:...`, class `0c0340`) to `Info.plist`.
- Guard Intel-specific vendor PCI config registers (`assertForcePower()` on `VS_CAP_22` and `configureLTR()` on `VS_CAP_15/16`) so they only run when `vendor == 0x8086`.
- Update `discoverTRPBridges()` to match AMD's USB4 PCIe downstream root ports.

### 4. Compatibility Checklist

- **Check `IOThunderboltFamily` is not loaded** (`kextstat | grep IOThunderbolt`): `TBReportNodes.cpp` defines `IOThunderboltController` / `IOThunderboltSwitchUSB4` / `IOThunderboltPort` so macOS `SPThunderboltReporter` works natively. If Apple's `IOThunderboltFamily.kext` is already loaded on your machine (common on desktop discrete TB cards), disable or rename `TBReportNodes` to avoid kernel class-name collisions.
- **SW CM only**: Legacy discrete controllers locked in Firmware Connection Manager (ICM) mode (e.g. Alpine Ridge / Titan Ridge) are not supported.
- **Safety tip**: Always keep `-lnlusb4_off` handy in OpenCore boot-args when testing on new hardware, and always inject via OpenCore EFI rather than `kmutil load`.
<img width="820" height="602" alt="Snipaste_2026-12-12_19-20-34" src="https://github.com/user-attachments/assets/98759d56-d183-4575-80e5-f84c5f0178c0" />
<img width="517" height="102" alt="Snipaste_2026-12-12_20-04-07" src="https://github.com/user-attachments/assets/9d1fddd7-812f-4eca-bfff-21cde795149a" />
