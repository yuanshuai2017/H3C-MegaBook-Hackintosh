#!/bin/bash
set -euo pipefail

KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
DST="$KEXT_DIR/IntelXe.kext"
BAK="$KEXT_DIR/IntelXe.kext.bak.pre_asyncccs"

if [ ! -d "$KEXT_DIR" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$BAK" ] || { echo "ERROR: backup not found: $BAK"; exit 1; }

TMP="$KEXT_DIR/IntelXe.kext.restore"
rm -rf "$TMP"
cp -R "$BAK" "$TMP"
rm -rf "$DST"
mv "$TMP" "$DST"
sync

echo "Restored original IntelXe.kext from $BAK (sha256: $(shasum -a 256 "$DST/Contents/MacOS/IntelXe" | awk '{print substr($1,1,16)}'))"
echo "Reboot to load the restored IntelXe.kext."
