#!/bin/bash
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo sh $0"; exit 1; }
rm -rf /Library/Extensions/IntelXeFB.kext /Library/Extensions/NMXAccel.kext /Library/Extensions/NMXAGDC.kext
rm -rf /Library/GPUBundles/NVMTLDriverLib.bundle /Library/GPUBundles/NVMTLDriver.bundle /Library/GPUBundles/nvmtl /Library/GPUBundles/nvmtl-allow.txt
launchctl bootout system/io.github.yusufklncc.intelxe.guard 2>/dev/null || true
rm -f /Library/LaunchDaemons/io.github.yusufklncc.intelxe.guard.plist
nvram intelxe-guard=ok intelxe-accel-off=ok 2>/dev/null || true
KC=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
KA=(--allow-missing-kdk)
[ -f /System/Library/Kernels/kernel ] && KA+=(--kernel /System/Library/Kernels/kernel)
kmutil create -n aux --volume-root / "${KA[@]}" \
  -B /System/Library/KernelCollections/BootKernelExtensions.kc \
  -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
  --repository /Library/Extensions -A "$KC.new" -z && mv -f "$KC.new" "$KC"
echo "UNINSTALL COMPLETE! Please reboot."
