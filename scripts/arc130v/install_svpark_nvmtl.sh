#!/bin/bash
set -euo pipefail
SRC="/Users/yuanshuai/Desktop/intel-arc130v/out/NVMTLDriver"
BUNDLE="/Library/GPUBundles/NVMTLDriverLib.bundle"
DST="$BUNDLE/Contents/MacOS/NVMTLDriver"
BAK="$BUNDLE/Contents/MacOS/NVMTLDriver.bak.pre_svpark"

[ -f "$SRC" ] || { echo "ERROR: missing $SRC (run build_local.sh first)"; exit 1; }
[ -f "$DST" ] || { echo "ERROR: missing $DST"; exit 1; }

if [ ! -f "$BAK" ]; then
  sudo cp -p "$DST" "$BAK"
  echo "Backed up previous NVMTLDriver -> $BAK"
fi

# Atomic replace (new inode) so already-running processes mapping the old binary never SIGBUS.
sudo install -o root -g wheel -m 755 "$SRC" "$DST"
sudo /usr/bin/codesign -f -s - "$BUNDLE"
echo "Installed svpark NVMTLDriver OK (sha256: $(shasum -a 256 "$DST" | awk '{print substr($1,1,12)}'))"
echo "Tip: CLI benchmarks & newly launched apps use it immediately; log out & back in (or reboot) so WindowServer reloads it."
