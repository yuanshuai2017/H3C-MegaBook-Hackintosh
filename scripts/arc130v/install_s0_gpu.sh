#!/bin/bash
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/intel-arc130v"
SRC_XE="$ROOT/out/IntelXe.kext"
SRC_FB="$ROOT/out/IntelXeFB.kext"
KEXT_DIR="/Volumes/OC/EFI/OC/Kexts"
DST_XE="$KEXT_DIR/IntelXe.kext"
DST_FB="/Library/Extensions/IntelXeFB.kext"
BAK_DIR="$ROOT/backups"
BAK_XE="$BAK_DIR/IntelXe.kext.bak.pre_s0gpu"
BAK_FB="$BAK_DIR/IntelXeFB.kext.bak.pre_s0gpu"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

[ -f "$SRC_XE/Contents/MacOS/IntelXe" ] || { echo "ERROR: missing built $SRC_XE"; exit 1; }
[ -f "$SRC_FB/Contents/MacOS/IntelXeFB" ] || { echo "ERROR: missing built $SRC_FB"; exit 1; }
[ -d "$DST_FB" ] || { echo "ERROR: missing existing $DST_FB"; exit 1; }
codesign -v "$SRC_FB" >/dev/null 2>&1 || { echo "ERROR: $SRC_FB is not codesigned"; exit 1; }
diff -u "$DST_FB/Contents/Info.plist" "$SRC_FB/Contents/Info.plist" || { echo "ERROR: IntelXeFB Info.plist differs — aborting"; exit 1; }

if [ ! -d "$KEXT_DIR" ]; then
  diskutil mount OC >/dev/null 2>&1 || sudo diskutil mount OC
fi
[ -d "$KEXT_DIR" ] || { echo "ERROR: $KEXT_DIR not mounted"; exit 1; }
[ -d "$DST_XE" ] || { echo "ERROR: missing existing $DST_XE"; exit 1; }

mkdir -p "$BAK_DIR"
if [ ! -d "$BAK_XE" ]; then
  ditto "$DST_XE" "$BAK_XE"
  echo "Backed up IntelXe.kext -> $BAK_XE"
else
  echo "Keeping existing backup: $BAK_XE"
fi
if [ ! -d "$BAK_FB" ]; then
  sudo ditto "$DST_FB" "$BAK_FB"
  echo "Backed up IntelXeFB.kext -> $BAK_FB"
else
  echo "Keeping existing backup: $BAK_FB"
fi

echo "== [1/3] Installing IntelXe.kext -> $DST_XE =="
rm -rf "$DST_XE.new"
cp -R "$SRC_XE" "$DST_XE.new"
rm -rf "$DST_XE"
mv "$DST_XE.new" "$DST_XE"
sync
echo "  IntelXe sha256: $(shasum -a 256 "$DST_XE/Contents/MacOS/IntelXe" | awk '{print substr($1,1,16)}')"

echo "== [2/3] Installing IntelXeFB.kext -> $DST_FB =="
sudo rm -rf "$DST_FB.new"
sudo ditto "$SRC_FB" "$DST_FB.new"
sudo xattr -dr com.apple.quarantine "$DST_FB.new" 2>/dev/null || true
sudo chown -R root:wheel "$DST_FB.new"
sudo chmod -R go-w "$DST_FB.new"
sudo /usr/bin/codesign -f -s - "$DST_FB.new"
sudo rm -rf "$DST_FB"
sudo mv "$DST_FB.new" "$DST_FB"
echo "  IntelXeFB sha256: $(shasum -a 256 "$DST_FB/Contents/MacOS/IntelXeFB" | awk '{print substr($1,1,16)}')"

echo "== [3/3] Rebuilding Auxiliary Kernel Collection =="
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
echo "Stage 1.2 GPU S0 Deep Idle kexts installed OK!"
echo "Rollback: $ROOT/scripts/rollback_s0_gpu.sh"
echo "Next: reboot, then run Stage 1.3 test (pmset sleepnow -> power button wake)."
