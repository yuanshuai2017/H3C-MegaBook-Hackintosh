#!/bin/bash
# One-command rollback to pre-svccs IntelXe.kext + NVMTLDriver (+ SSV bundle).
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
BAK="$ROOT/backups"
OC_KEXTS="/Volumes/OC/EFI/OC/Kexts"
LIB_PLUGIN="/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver"

if [ ! -d "$OC_KEXTS" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi

if [ -d "$BAK/IntelXe.kext.bak.pre_svccs" ]; then
  rm -rf "$OC_KEXTS/IntelXe.kext"
  cp -R "$BAK/IntelXe.kext.bak.pre_svccs" "$OC_KEXTS/IntelXe.kext"
  echo "Restored $OC_KEXTS/IntelXe.kext"
fi

if [ -f "$BAK/NVMTLDriver.bak.pre_svccs" ]; then
  sudo install -m 755 "$BAK/NVMTLDriver.bak.pre_svccs" "$LIB_PLUGIN"
  sudo codesign -f -s - "$LIB_PLUGIN" >/dev/null 2>&1 || true
  echo "Restored $LIB_PLUGIN"
  # Re-stage SSV bundle with restored NVMTLDriver if ssv-install is available
  cp "$BAK/NVMTLDriver.bak.pre_svccs" "$ROOT/out/NVMTLDriver"
  "$ROOT/scripts/stage_ssv_bundle.sh"
  sudo "$ROOT/out/ssv-stage/ssv-install.sh" --apply
fi

sync
echo "Rollback complete. Reboot to restore previous binaries."
