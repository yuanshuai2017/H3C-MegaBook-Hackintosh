#!/bin/bash
# Safe one-command installer for LNL Shared IOSurface Tile4 + Flat-CCS (IntelXe.kext + NVMTLDriver + SSV bundle).
# Backs up current IntelXe.kext & NVMTLDriver to backups/ before replacing anything.
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
OUT="$ROOT/out"
BAK="$ROOT/backups"
KEXT_SRC="$OUT/IntelXe.kext"
PLUGIN_SRC="$OUT/NVMTLDriver"
STAGE="$OUT/ssv-stage"
OC_KEXTS="/Volumes/OC/EFI/OC/Kexts"
LIB_PLUGIN="/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/NVMTLDriver"

[ -f "$KEXT_SRC/Contents/MacOS/IntelXe" ] || { echo "ERROR: missing $KEXT_SRC (run build_local.sh)"; exit 1; }
[ -f "$PLUGIN_SRC" ] || { echo "ERROR: missing $PLUGIN_SRC (run build_local.sh)"; exit 1; }
[ -x "$STAGE/ssv-install.sh" ] || { echo "ERROR: missing $STAGE/ssv-install.sh (run stage_ssv_bundle.sh)"; exit 1; }

mkdir -p "$BAK"

echo "=== [1/4] Mounting OC EFI and backing up current IntelXe.kext + NVMTLDriver ==="
if [ ! -d "$OC_KEXTS" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$OC_KEXTS" ] || { echo "ERROR: $OC_KEXTS not mounted"; exit 1; }

if [ ! -d "$BAK/IntelXe.kext.bak.pre_svccs" ] && [ -d "$OC_KEXTS/IntelXe.kext" ]; then
  cp -R "$OC_KEXTS/IntelXe.kext" "$BAK/IntelXe.kext.bak.pre_svccs"
  echo "  backed up IntelXe.kext -> $BAK/IntelXe.kext.bak.pre_svccs"
fi
if [ ! -f "$BAK/NVMTLDriver.bak.pre_svccs" ] && [ -f "$LIB_PLUGIN" ]; then
  cp "$LIB_PLUGIN" "$BAK/NVMTLDriver.bak.pre_svccs"
  echo "  backed up NVMTLDriver  -> $BAK/NVMTLDriver.bak.pre_svccs"
fi

echo "=== [2/4] Installing IntelXe.kext -> $OC_KEXTS/IntelXe.kext ==="
TMP_KEXT="$OC_KEXTS/IntelXe.kext.new"
rm -rf "$TMP_KEXT"
cp -R "$KEXT_SRC" "$TMP_KEXT"
rm -rf "$OC_KEXTS/IntelXe.kext"
mv "$TMP_KEXT" "$OC_KEXTS/IntelXe.kext"
echo "  IntelXe sha256: $(shasum -a 256 "$OC_KEXTS/IntelXe.kext/Contents/MacOS/IntelXe" | awk '{print substr($1,1,16)}')"

echo "=== [3/4] Installing NVMTLDriver -> $LIB_PLUGIN ==="
sudo install -m 755 "$PLUGIN_SRC" "$LIB_PLUGIN"
sudo codesign -f -s - "$LIB_PLUGIN" >/dev/null 2>&1 || true
echo "  NVMTLDriver sha256: $(shasum -a 256 "$LIB_PLUGIN" | awk '{print substr($1,1,16)}')"

echo "=== [4/4] Updating SSV /System/Library/Extensions/NVMTLDriver.bundle ==="
sudo "$STAGE/ssv-install.sh" --apply

sync
echo ""
echo "Installed cleanly! Reboot to activate Shared IOSurface Tile4 + Flat-CCS."
echo "  Runtime kill-switch:  sudo sysctl debug.intelxe.surfvram_ccs=0"
echo "  Boot-arg kill-switch: -intelxe_nosurfvramccs"
echo "  Full rollback script: sudo $ROOT/scripts/rollback_svccs.sh"
