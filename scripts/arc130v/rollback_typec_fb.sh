#!/bin/bash
# Roll back IntelXeFB.kext (and NMXAccel.kext if backed up) to pre-Type-C backups and rebuild AuxKC.
set -euo pipefail

BAK_DIR="/Users/yuanshuai/Desktop/intel-arc130v/backups"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

restore_one() {
  local name="$1"
  local dst="/Library/Extensions/$name.kext"
  local bak="$BAK_DIR/$name.kext.bak.pre_typec"
  [ -d "$bak" ] || { echo "Skipping $name (no backup at $bak)"; return 0; }
  echo "== Restoring pre-Type-C $name.kext from $bak =="
  sudo rm -rf "$dst.new"
  sudo ditto "$bak" "$dst.new"
  sudo chown -R root:wheel "$dst.new"
  sudo chmod -R go-w "$dst.new"
  sudo /usr/bin/codesign -f -s - "$dst.new"
  sudo rm -rf "$dst"
  sudo mv "$dst.new" "$dst"
}

restore_one IntelXeFB
restore_one NMXAccel

OC_XE_DST="/Volumes/OC/EFI/OC/Kexts/IntelXe.kext"
OC_XE_BAK="$BAK_DIR/IntelXe.kext.bak.pre_typec"
if [ -d "$OC_XE_BAK" ] && [ -d "/Volumes/OC/EFI/OC/Kexts" ]; then
  echo "== Restoring pre-Type-C IntelXe.kext onto /Volumes/OC from $OC_XE_BAK =="
  rm -rf "$OC_XE_DST.new"
  ditto --norsrc "$OC_XE_BAK" "$OC_XE_DST.new"
  rm -rf "$OC_XE_DST"
  mv "$OC_XE_DST.new" "$OC_XE_DST"
  find "$OC_XE_DST" -name '._*' -delete 2>/dev/null || true
fi

NV_BUNDLE="/Library/GPUBundles/NVMTLDriverLib.bundle"
NV_DST="$NV_BUNDLE/Contents/MacOS/NVMTLDriver"
NV_BAK="$BAK_DIR/NVMTLDriver.bak.pre_typec"
if [ -f "$NV_BAK" ] && [ -d "$NV_BUNDLE" ]; then
  echo "== Restoring pre-Type-C NVMTLDriver from $NV_BAK =="
  sudo cp -p "$NV_BAK" "$NV_DST.new"
  sudo chown root:wheel "$NV_DST.new"
  sudo chmod 755 "$NV_DST.new"
  sudo mv -f "$NV_DST.new" "$NV_DST"
  sudo /usr/bin/codesign -f -s - "$NV_BUNDLE"
fi
sudo rm -f /Library/GPUBundles/NVMTLDriver.use-library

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
  echo "  FAIL  kmutil failed; see $LOG"
  tail -n 30 "$LOG" || true
  exit 1
fi

sudo nvram -d intelxefb-pipeb 2>/dev/null || true
sudo nvram -d nmx-heads 2>/dev/null || true
echo "Rolled back OK. Reboot to apply."
