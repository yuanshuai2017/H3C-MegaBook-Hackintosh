#!/bin/bash
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo sh $0"; exit 1; }
HERE="$(cd "$(dirname "$0")" && pwd)"
TAR="$HERE/payload.tar"
[ -f "$TAR" ] || { echo "Missing $TAR"; exit 1; }

STAGE="/tmp/lnl_ui_stage"
rm -rf "$STAGE" && mkdir -p "$STAGE"
tar -xf "$TAR" -C "$STAGE"

echo "=== [1/4] Updating /Library/Extensions (clean LF Info.plist + ad-hoc codesign) ==="
for k in IntelXeFB.kext NMXAccel.kext NMXAGDC.kext; do
    rm -rf "/Library/Extensions/$k"
    ditto "$STAGE/Library/Extensions/$k" "/Library/Extensions/$k"
    xattr -dr com.apple.quarantine "/Library/Extensions/$k" 2>/dev/null || true
    chown -R root:wheel "/Library/Extensions/$k"
    chmod -R go-w "/Library/Extensions/$k"
    /usr/bin/codesign -f -s - "/Library/Extensions/$k"
    echo "  ok  /Library/Extensions/$k (ver=$(defaults read "/Library/Extensions/$k/Contents/Info" CFBundleVersion))"
done

echo "=== [2/4] Updating /Library/GPUBundles ==="
mkdir -p /Library/GPUBundles
rm -rf /Library/GPUBundles/NVMTLDriver.bundle /Library/GPUBundles/NVMTLDriverLib.bundle /Library/GPUBundles/nvmtl
ditto "$STAGE/Library/GPUBundles/NVMTLDriverLib.bundle" /Library/GPUBundles/NVMTLDriverLib.bundle
ditto "$STAGE/Library/GPUBundles/nvmtl" /Library/GPUBundles/nvmtl
install -o root -g wheel -m 644 "$STAGE/Library/GPUBundles/nvmtl-allow.txt" /Library/GPUBundles/nvmtl-allow.txt
xattr -dr com.apple.quarantine /Library/GPUBundles/NVMTLDriverLib.bundle /Library/GPUBundles/nvmtl 2>/dev/null || true
chown -R root:wheel /Library/GPUBundles/NVMTLDriverLib.bundle /Library/GPUBundles/nvmtl
chmod -R go-w /Library/GPUBundles/NVMTLDriverLib.bundle /Library/GPUBundles/nvmtl
/usr/bin/codesign -f -s - /Library/GPUBundles/NVMTLDriverLib.bundle
echo "  ok  /Library/GPUBundles/NVMTLDriverLib.bundle + nvmtl"

echo "=== [3/4] Rebuilding Auxiliary Kernel Collection (kmutil) ==="
KC=/Library/KernelCollections/AuxiliaryKernelExtensions.kc
KA=(--allow-missing-kdk)
[ -f /System/Library/Kernels/kernel ] && KA+=(--kernel /System/Library/Kernels/kernel)
LOG="/tmp/auxkc_lnl.log"
if kmutil create -n aux --volume-root / "${KA[@]}" \
     -B /System/Library/KernelCollections/BootKernelExtensions.kc \
     -S /System/Library/KernelCollections/SystemKernelExtensions.kc \
     --repository /Library/Extensions -A "$KC.new" -z >"$LOG" 2>&1 && [ -s "$KC.new" ]; then
    mv -f "$KC.new" "$KC"
    echo "  ok  Rebuilt $KC ($(ls -lh "$KC" | awk '{print $5}'))"
else
    rm -f "$KC.new"
    echo "  FAIL kmutil failed! Log:"
    cat "$LOG"
    exit 1
fi

echo "=== [4/4] Requesting macOS kext approval (triggers System Settings prompt if needed) ==="
kmutil load -p /Library/Extensions/NMXAccel.kext 2>&1 || true
kmutil load -p /Library/Extensions/NMXAGDC.kext 2>&1 || true
rm -rf "$STAGE"

echo ""
echo "================================================================="
echo "NEXT STEP:"
echo "  1. Open System Settings -> Privacy & Security (系统设置 -> 隐私与安全性)"
echo "  2. Scroll to bottom: if you see Allow (允许) for blocked system"
echo "     software (NMXAccel / NMXAGDC), click Allow and confirm."
echo "  3. Reboot from USB EFI (esp)!"
echo "================================================================="
