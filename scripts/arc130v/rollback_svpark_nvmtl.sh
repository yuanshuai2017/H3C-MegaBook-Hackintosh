#!/bin/bash
set -euo pipefail
BUNDLE="/Library/GPUBundles/NVMTLDriverLib.bundle"
DST="$BUNDLE/Contents/MacOS/NVMTLDriver"
BAK="$BUNDLE/Contents/MacOS/NVMTLDriver.bak.pre_svpark"

[ -f "$BAK" ] || { echo "ERROR: backup not found: $BAK"; exit 1; }
sudo install -o root -g wheel -m 755 "$BAK" "$DST"
sudo /usr/bin/codesign -f -s - "$BUNDLE"
echo "Restored $DST from $BAK (sha256: $(shasum -a 256 "$DST" | awk '{print substr($1,1,12)}'))"
echo "Log out & back in (or reboot) to reload WindowServer."
