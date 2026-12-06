#!/bin/bash
# Roll back BOTH IntelXe.kext (OpenCore EFI) and IntelXeFB.kext (/Library/Extensions + AuxKC)
# to the exact pre-DMC working backup saved in /Users/yuanshuai/Desktop/intel-arc130v/backups/.
set -euo pipefail

BAK_DIR="/Users/yuanshuai/Desktop/intel-arc130v/backups"
BAK_XE="$BAK_DIR/IntelXe.kext.bak.pre_dmc"
BAK_FB="$BAK_DIR/IntelXeFB.kext.bak.pre_dmc"
KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
DST_XE="$KEXT_DIR/IntelXe.kext"
DST_FB="/Library/Extensions/IntelXeFB.kext"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

if [ -d "$BAK_XE" ]; then
  if [ ! -d "$KEXT_DIR" ]; then
    diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
  fi
  echo "== Restoring IntelXe.kext from $BAK_XE =="
  rm -rf "$KEXT_DIR/IntelXe.kext.restore"
  cp -R "$BAK_XE" "$KEXT_DIR/IntelXe.kext.restore"
  rm -rf "$DST_XE"
  mv "$KEXT_DIR/IntelXe.kext.restore" "$DST_XE"
  sync
  echo "  ok    IntelXe.kext restored"
else
  echo "WARN: $BAK_XE not found (skipping IntelXe.kext)"
fi

if [ -d "$BAK_FB" ]; then
  echo "== Restoring IntelXeFB.kext from $BAK_FB =="
  sudo rm -rf "$DST_FB.new"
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
    echo "  ok    $KC rebuilt"
  else
    sudo rm -f "$KC.new"
    echo "  FAIL  kmutil failed; see $LOG"
    tail -n 30 "$LOG" || true
    exit 1
  fi
else
  echo "ERROR: $BAK_FB not found"
  exit 1
fi

echo "Rollback complete. Reboot to restore the exact pre-DMC state."
