#!/bin/bash
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
BAK_DIR="$ROOT/backups"

for k in HybridPM.kext IntelXe.kext; do
  [ -f "$ROOT/out/$k/Contents/MacOS/${k%.kext}" ] || { echo "ERROR: missing built $ROOT/out/$k"; exit 1; }
done

if [ ! -d "$KEXT_DIR" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$KEXT_DIR" ] || { echo "ERROR: $KEXT_DIR not mounted"; exit 1; }
mkdir -p "$BAK_DIR"

for k in HybridPM.kext IntelXe.kext; do
  DST="$KEXT_DIR/$k"
  BAK="$BAK_DIR/${k}.bak.pre_hwp_pkgctl"
  if [ ! -d "$BAK" ] && [ -d "$DST" ]; then
    ditto "$DST" "$BAK"
    echo "Backed up $k -> $BAK"
  fi
  rm -rf "$DST.new"
  cp -R "$ROOT/out/$k" "$DST.new"
  rm -rf "$DST"
  mv "$DST.new" "$DST"
  echo "Installed $k -> $DST (sha256: $(shasum -a 256 "$DST/Contents/MacOS/${k%.kext}" | awk '{print substr($1,1,16)}'))"
done
sync
echo "Done! Reboot to load the updated HybridPM.kext + IntelXe.kext (no AuxKC rebuild needed)."
