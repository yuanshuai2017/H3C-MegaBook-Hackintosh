#!/bin/bash
set -euo pipefail

DST="/Library/Extensions/IntelXeFB.kext"
BAK="/Users/yuanshuai/Desktop/others/backups/IntelXeFB.kext.bak.pre_rotate"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

[ -d "$BAK" ] || { echo "ERROR: backup not found at $BAK"; exit 1; }

echo "== Restoring original IntelXeFB.kext from $BAK =="
sudo rm -rf "$DST.new"
sudo ditto "$BAK" "$DST.new"
sudo chown -R root:wheel "$DST.new"
sudo chmod -R go-w "$DST.new"
sudo /usr/bin/codesign -f -s - "$DST.new"
sudo rm -rf "$DST"
sudo mv "$DST.new" "$DST"

echo "== Rebuilding Auxiliary Kernel Collection =="
KA=(--allow-missing-kdk)
[ -f /System/Library/Kernels/kernel ] && KA+=(--kernel /System/Library/Kernels/kernel)
LOG=$(mktemp -t auxkc_rollback)
if sudo kmutil create -n aux --volume-root / "${KA[@]}" \
     -B /System/Library/KernelCollections/BootKernelExtensions.kc \
     -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
     --repository /Library/Extensions -A "$KC.new" -z >"$LOG" 2>&1 \
   && [ -s "$KC.new" ]; then
  sudo mv -f "$KC.new" "$KC"
  echo "  ok    $KC rebuilt (log: $LOG)"
else
  sudo rm -f "$KC.new"
  echo "  FAIL  kmutil failed; see $LOG"
  tail -n 30 "$LOG" || true
  exit 1
fi

echo "Rolled back IntelXeFB.kext OK (sha256: $(shasum -a 256 "$DST/Contents/MacOS/IntelXeFB" | awk '{print substr($1,1,16)}')). Reboot to apply."
