#!/bin/bash
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
DST_XE="$KEXT_DIR/IntelXe.kext"
DST_FB="/Library/Extensions/IntelXeFB.kext"
BAK_XE="$ROOT/backups/IntelXe.kext.bak.pre_s0gpu"
BAK_FB="$ROOT/backups/IntelXeFB.kext.bak.pre_s0gpu"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

if [ ! -d "$KEXT_DIR" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$BAK_XE" ] || { echo "ERROR: missing backup $BAK_XE"; exit 1; }
[ -d "$BAK_FB" ] || { echo "ERROR: missing backup $BAK_FB"; exit 1; }

echo "== Restoring IntelXe.kext =="
rm -rf "$DST_XE.old"
mv "$DST_XE" "$DST_XE.old" 2>/dev/null || true
cp -R "$BAK_XE" "$DST_XE"
rm -rf "$DST_XE.old"
sync

echo "== Restoring IntelXeFB.kext =="
sudo rm -rf "$DST_FB.old"
sudo ditto "$BAK_FB" "$DST_FB.new"
sudo chown -R root:wheel "$DST_FB.new"
sudo chmod -R go-w "$DST_FB.new"
sudo /usr/bin/codesign -f -s - "$DST_FB.new"
sudo rm -rf "$DST_FB"
sudo mv "$DST_FB.new" "$DST_FB"

echo "== Rebuilding Auxiliary Kernel Collection =="
KA=(--allow-missing-kdk)
[ -f /System/Library/Kernels/kernel ] && KA+=(--kernel /System/Library/Kernels/kernel)
LOG=$(mktemp -t auxkc)
if sudo kmutil create -n aux --volume-root / "${KA[@]}" \
     -B /System/Library/KernelCollections/BootKernelExtensions.kc \
     -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
     --repository /Library/Extensions -A "$KC.new" -z >"$LOG" 2>&1 \
   && [ -s "$KC.new" ]; then
  sudo mv -f "$KC.new" "$KC"
  echo "  ok    $KC rebuilt (log: $LOG)"
else
  sudo rm -f "$KC.new"
  echo "  FAIL  kmutil failed. Log: $LOG"
  tail -n 30 "$LOG" || true
  exit 1
fi
echo "Rolled back IntelXe.kext + IntelXeFB.kext OK. Reboot to take effect."
