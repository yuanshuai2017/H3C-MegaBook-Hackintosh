#!/bin/bash
set -euo pipefail

SRC="/Users/yuanshuai/Desktop/intel-arc130v/out/IntelXe.kext"
KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
DST="$KEXT_DIR/IntelXe.kext"
BAK="$KEXT_DIR/IntelXe.kext.bak.pre_asyncccs"

[ -f "$SRC/Contents/MacOS/IntelXe" ] || { echo "ERROR: missing built $SRC"; exit 1; }
if [ ! -d "$KEXT_DIR" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$KEXT_DIR" ] || { echo "ERROR: $KEXT_DIR not mounted"; exit 1; }

if [ ! -d "$BAK" ] && [ -d "$DST" ]; then
  cp -R "$DST" "$BAK"
  echo "Backed up original IntelXe.kext -> $BAK"
fi

TMP="$KEXT_DIR/IntelXe.kext.new"
rm -rf "$TMP"
cp -R "$SRC" "$TMP"
rm -rf "$DST"
mv "$TMP" "$DST"
sync

echo "Installed async-sysCcsClear IntelXe.kext -> $DST"
echo "  sha256: $(shasum -a 256 "$DST/Contents/MacOS/IntelXe" | awk '{print substr($1,1,16)}')"
echo "  backup: $BAK"
echo "Runtime A/B switch: sudo sysctl -w debug.intelxe.sys_flat_ccs_async=0 (or 1)"
echo "Reboot to load the new IntelXe.kext."
