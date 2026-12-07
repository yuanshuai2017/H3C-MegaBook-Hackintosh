#!/bin/bash
# Install newly built IntelXeFB.kext + NMXAccel.kext (LNL Type-C DP Alt Mode Pipe B + zero-copy Pipe B flips + HW VBL)
# to /Library/Extensions and rebuild AuxKC.
# Preserves untouched pre-Type-C backups at backups/IntelXeFB.kext.bak.pre_typec and backups/NMXAccel.kext.bak.pre_typec.
set -euo pipefail

OUT="/Users/yuanshuai/Desktop/intel-arc130v/out"
BAK_DIR="/Users/yuanshuai/Desktop/intel-arc130v/backups"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

install_one() {
  local name="$1"
  local src="$OUT/$name.kext"
  local dst="/Library/Extensions/$name.kext"
  local bak="$BAK_DIR/$name.kext.bak.pre_typec"

  [ -f "$src/Contents/MacOS/$name" ] || { echo "ERROR: missing built $src"; exit 1; }
  [ -d "$dst" ] || { echo "ERROR: missing existing $dst"; exit 1; }
  codesign -v "$src" >/dev/null 2>&1 || { echo "ERROR: $src is not codesigned"; exit 1; }
  diff -u "$dst/Contents/Info.plist" "$src/Contents/Info.plist" || { echo "ERROR: $name Info.plist differs — aborting"; exit 1; }

  mkdir -p "$BAK_DIR"
  if [ ! -d "$bak" ]; then
    sudo ditto "$dst" "$bak"
    echo "Backed up original $name.kext -> $bak"
  else
    echo "Keeping existing untouched backup: $bak"
  fi

  echo "== Installing $name.kext =="
  sudo rm -rf "$dst.new"
  sudo ditto "$src" "$dst.new"
  sudo xattr -dr com.apple.quarantine "$dst.new" 2>/dev/null || true
  sudo chown -R root:wheel "$dst.new"
  sudo chmod -R go-w "$dst.new"
  sudo /usr/bin/codesign -f -s - "$dst.new"
  sudo rm -rf "$dst"
  sudo mv "$dst.new" "$dst"
  echo "  $name sha256: $(shasum -a 256 "$dst/Contents/MacOS/$name" | awk '{print substr($1,1,16)}')"
}

install_one IntelXeFB
install_one NMXAccel

# Also install updated IntelXe.kext (multi-head surfvram_wsfull fix) onto OpenCore EFI (/Volumes/OC/EFI/OC/Kexts)
OC_XE_SRC="$OUT/IntelXe.kext"
OC_XE_DST="/Volumes/OC/EFI/OC/Kexts/IntelXe.kext"
OC_XE_BAK="$BAK_DIR/IntelXe.kext.bak.pre_typec"
if [ -f "$OC_XE_SRC/Contents/MacOS/IntelXe" ] && [ -d "$OC_XE_DST" ]; then
  codesign -v "$OC_XE_SRC" >/dev/null 2>&1 || { echo "ERROR: $OC_XE_SRC is not codesigned"; exit 1; }
  diff -u "$OC_XE_DST/Contents/Info.plist" "$OC_XE_SRC/Contents/Info.plist" || { echo "ERROR: IntelXe Info.plist differs — aborting"; exit 1; }
  if [ ! -d "$OC_XE_BAK" ]; then
    ditto --norsrc "$OC_XE_DST" "$OC_XE_BAK"
    echo "Backed up original IntelXe.kext -> $OC_XE_BAK"
  else
    echo "Keeping existing untouched backup: $OC_XE_BAK"
  fi
  echo "== Installing IntelXe.kext into $OC_XE_DST =="
  rm -rf "$OC_XE_DST.new"
  ditto --norsrc "$OC_XE_SRC" "$OC_XE_DST.new"
  rm -rf "$OC_XE_DST"
  mv "$OC_XE_DST.new" "$OC_XE_DST"
  find "$OC_XE_DST" -name '._*' -delete 2>/dev/null || true
  echo "  IntelXe sha256: $(shasum -a 256 "$OC_XE_DST/Contents/MacOS/IntelXe" | awk '{print substr($1,1,16)}')"
else
  echo "WARNING: /Volumes/OC/EFI/OC/Kexts/IntelXe.kext not mounted/found — mount OC EFI and re-run!"
fi

# Also install updated NVMTLDriver (12 scan-out slots + multi-head busy-drop fix) into /Library/GPUBundles
# without modifying the sealed SSV volume, and enable /Library/GPUBundles/NVMTLDriver.use-library.
NV_SRC="$OUT/NVMTLDriver"
NV_BUNDLE="/Library/GPUBundles/NVMTLDriverLib.bundle"
NV_DST="$NV_BUNDLE/Contents/MacOS/NVMTLDriver"
NV_BAK="$BAK_DIR/NVMTLDriver.bak.pre_typec"
if [ -f "$NV_SRC" ] && [ -f "$NV_DST" ]; then
  codesign -v "$NV_SRC" >/dev/null 2>&1 || { echo "ERROR: $NV_SRC is not codesigned"; exit 1; }
  if [ ! -f "$NV_BAK" ]; then
    sudo cp -p "$NV_DST" "$NV_BAK"
    echo "Backed up original NVMTLDriver -> $NV_BAK"
  else
    echo "Keeping existing untouched backup: $NV_BAK"
  fi
  echo "== Installing NVMTLDriver (12 scanout slots) into $NV_BUNDLE =="
  sudo cp "$NV_SRC" "$NV_DST.new"
  sudo chown root:wheel "$NV_DST.new"
  sudo chmod 755 "$NV_DST.new"
  sudo /usr/bin/codesign -f -s - "$NV_DST.new"
  sudo mv -f "$NV_DST.new" "$NV_DST"
  sudo /usr/bin/codesign -f -s - "$NV_BUNDLE"
  sudo touch /Library/GPUBundles/NVMTLDriver.use-library
  echo "  NVMTLDriver sha256: $(shasum -a 256 "$NV_DST" | awk '{print substr($1,1,16)}')"
fi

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
  echo "  FAIL  kmutil failed; previous AuxKC unchanged. Log: $LOG"
  tail -n 30 "$LOG" || true
  exit 1
fi

echo ""
echo "Installed IntelXeFB.kext + NMXAccel.kext OK."
echo "Reboot to load the updated kexts."
