#!/bin/bash
set -euo pipefail

SRC="/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/out/IntelXeFB.kext"
DST="/Library/Extensions/IntelXeFB.kext"
BAK_DIR="/Users/yuanshuai/Desktop/others/backups"
BAK="$BAK_DIR/IntelXeFB.kext.bak.pre_rotate"
KC="/Library/KernelCollections/AuxiliaryKernelExtensions.kc"

[ -f "$SRC/Contents/MacOS/IntelXeFB" ] || { echo "ERROR: missing built $SRC"; exit 1; }
[ -d "$DST" ] || { echo "ERROR: missing existing $DST"; exit 1; }
codesign -v "$SRC" >/dev/null 2>&1 || { echo "ERROR: $SRC is not codesigned"; exit 1; }
diff -u "$DST/Contents/Info.plist" "$SRC/Contents/Info.plist" || { echo "ERROR: Info.plist differs — aborting"; exit 1; }

mkdir -p "$BAK_DIR"
if [ ! -d "$BAK" ]; then
  sudo ditto "$DST" "$BAK"
  echo "Backed up original IntelXeFB.kext -> $BAK"
  echo "  backup sha256: $(shasum -a 256 "$BAK/Contents/MacOS/IntelXeFB" | awk '{print substr($1,1,16)}')"
else
  echo "Keeping existing untouched backup: $BAK"
fi

echo "== Installing IntelXeFB.kext (Metal compositing rotation support) =="
sudo rm -rf "$DST.new"
sudo ditto "$SRC" "$DST.new"
sudo xattr -dr com.apple.quarantine "$DST.new" 2>/dev/null || true
sudo chown -R root:wheel "$DST.new"
sudo chmod -R go-w "$DST.new"
sudo /usr/bin/codesign -f -s - "$DST.new"
sudo rm -rf "$DST"
sudo mv "$DST.new" "$DST"

echo "== Rebuilding Auxiliary Kernel Collection =="
KA=(--allow-missing-kdk)
[ -f /System/Library/Kernels/kernel ] && KA+=(--kernel /System/Library/Kernels/kernel)
LOG=$(mktemp -t auxkc_rotate)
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
echo "Installed IntelXeFB.kext (rotation build) OK"
echo "  sha256: $(shasum -a 256 "$DST/Contents/MacOS/IntelXeFB" | awk '{print substr($1,1,16)}')"
echo "  backup: $BAK"
echo "  rollback: /Users/yuanshuai/Desktop/others/IntelXeFB-rotate/scripts/rollback_rotate_fb.sh"
echo "  emergency boot-arg: -intelxefb_norotate"
echo "Reboot to load the new IntelXeFB.kext."
