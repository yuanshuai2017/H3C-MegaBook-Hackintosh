#!/bin/bash
# Safe installer for freshly built libnvmtl_translate.dylib (/Library/GPUBundles + SSV snapshot).
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
OUT="$ROOT/out"
BAK="$ROOT/backups"
XL_SRC="$OUT/libnvmtl_translate.dylib"
STAGE="$OUT/ssv-stage"
LIB_XL="/Library/GPUBundles/NVMTLDriverLib.bundle/Contents/MacOS/libnvmtl_translate.dylib"

[ -f "$XL_SRC" ] || { echo "ERROR: missing $XL_SRC"; exit 1; }
[ -x "$STAGE/ssv-install.sh" ] || { echo "ERROR: missing $STAGE/ssv-install.sh (run stage_ssv_bundle.sh)"; exit 1; }

mkdir -p "$BAK"
if [ ! -f "$BAK/libnvmtl_translate.dylib.bak.pre_fix" ] && [ -f "$LIB_XL" ]; then
  cp "$LIB_XL" "$BAK/libnvmtl_translate.dylib.bak.pre_fix"
  echo "  backed up original libnvmtl_translate.dylib -> $BAK/libnvmtl_translate.dylib.bak.pre_fix"
fi

echo "=== [1/2] Installing libnvmtl_translate.dylib -> $LIB_XL ==="
sudo install -m 755 "$XL_SRC" "$LIB_XL"
sudo codesign -f -s - "$LIB_XL" >/dev/null 2>&1 || true
echo "  sha256: $(shasum -a 256 "$LIB_XL" | awk '{print substr($1,1,16)}')"

echo "=== [2/2] Updating SSV /System/Library/Extensions/NVMTLDriver.bundle ==="
sudo "$STAGE/ssv-install.sh" --apply

sync
echo ""
echo "Installed cleanly! Reboot to activate new libnvmtl_translate.dylib in SSV."
