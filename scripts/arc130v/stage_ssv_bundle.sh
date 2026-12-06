#!/bin/bash
# Stage /Users/yuanshuai/Desktop/intel-arc130v/out/ssv-stage/ for ssv-install.sh
# using our latest built out/NVMTLDriver + currently installed /Library/GPUBundles companions.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$ROOT/intel-gpu-macos-driver"
STAGE="$ROOT/out/ssv-stage"
LIB_BUNDLE="/Library/GPUBundles/NVMTLDriverLib.bundle"
LIB_NVMTL="/Library/GPUBundles/nvmtl"
BUILT_PLUGIN="$ROOT/out/NVMTLDriver"
BUILT_XLATE="$ROOT/out/libnvmtl_translate.dylib"
XLATE_SRC="$LIB_BUNDLE/Contents/MacOS/libnvmtl_translate.dylib"
[ -f "$BUILT_XLATE" ] && XLATE_SRC="$BUILT_XLATE"

[ -f "$BUILT_PLUGIN" ] || { echo "ERROR: missing $BUILT_PLUGIN (run build_local.sh first)"; exit 1; }
[ -d "$LIB_BUNDLE" ] || { echo "ERROR: missing $LIB_BUNDLE"; exit 1; }
[ -f "$LIB_NVMTL/libvulkan_intel.dylib" ] || { echo "ERROR: missing $LIB_NVMTL/libvulkan_intel.dylib"; exit 1; }

rm -rf "$STAGE"
mkdir -p "$STAGE/system-layout/NVMTLDriver.bundle/Contents/MacOS" \
         "$STAGE/system-layout/NVMTLDriver.bundle/Contents/Frameworks/nvmtl" \
         "$STAGE/system-layout/NVMTLDriver.bundle/Contents/Resources"

# 1. Copy ssv-install.sh and build sigcheck
install -m 755 "$REPO/user/tools/ssv-install.sh" "$STAGE/ssv-install.sh"
clang -O2 -Wall -Wextra "$REPO/user/tools/sigcheck.c" -o "$STAGE/sigcheck"

# 2. Assemble self-contained NVMTLDriver.bundle for /System/Library/Extensions/
B="$STAGE/system-layout/NVMTLDriver.bundle/Contents"
cp "$LIB_BUNDLE/Contents/Info.plist" "$B/Info.plist"
install -m 755 "$BUILT_PLUGIN" "$B/MacOS/NVMTLDriver"
install -m 755 "$XLATE_SRC" "$B/MacOS/libnvmtl_translate.dylib"
cp "$LIB_BUNDLE/Contents/MacOS/nvmtl-air-dis" "$B/MacOS/nvmtl-air-dis"
cp -R "$LIB_BUNDLE/Contents/MacOS/air-runtime" "$B/MacOS/air-runtime"
if [ -d "$LIB_BUNDLE/Contents/Resources/air-runtime" ]; then
  cp -R "$LIB_BUNDLE/Contents/Resources/air-runtime" "$B/Resources/air-runtime"
fi

# Companion dylibs inside Contents/Frameworks/nvmtl/ (resolved by nvmtl_companion() under WebKit sandbox).
# Keep libvulkan_intel.dylib byte-identical to /Library/GPUBundles/nvmtl/libvulkan_intel.dylib (preflight checks sha256!).
cp "$LIB_NVMTL/libvulkan_intel.dylib" "$B/Frameworks/nvmtl/libvulkan_intel.dylib"
install -m 755 "$XLATE_SRC" "$B/Frameworks/nvmtl/libnvmtl_translate.dylib"

# Bundle VideoToolbox hardware decoder + its FFmpeg companion libs so com.apple.WebKit.GPU can
# dlopen them from /System/Library/Extensions (com.apple.WebKit.GPUProcess.sb blocks file-map-executable
# under /Library/GPUBundles). Rewrite LC_ID_DYLIB / LC_LOAD_DYLIB to @loader_path and ad-hoc re-sign.
for f in libintelxeav1dec.dylib libavcodec.63.dylib libavutil.61.dylib; do
  [ -f "$LIB_NVMTL/$f" ] || { echo "ERROR: missing $LIB_NVMTL/$f"; exit 1; }
  cp "$LIB_NVMTL/$f" "$B/Frameworks/nvmtl/$f"
  chmod 755 "$B/Frameworks/nvmtl/$f"
done
install_name_tool -id "@loader_path/libavutil.61.dylib" \
  "$B/Frameworks/nvmtl/libavutil.61.dylib"
install_name_tool -id "@loader_path/libavcodec.63.dylib" \
  -change "/Library/GPUBundles/nvmtl/libavutil.61.dylib" "@loader_path/libavutil.61.dylib" \
  "$B/Frameworks/nvmtl/libavcodec.63.dylib"
install_name_tool -id "@loader_path/libintelxeav1dec.dylib" \
  -change "/Library/GPUBundles/nvmtl/libavcodec.63.dylib" "@loader_path/libavcodec.63.dylib" \
  -change "/Library/GPUBundles/nvmtl/libavutil.61.dylib" "@loader_path/libavutil.61.dylib" \
  "$B/Frameworks/nvmtl/libintelxeav1dec.dylib"

chmod 755 "$B/MacOS/NVMTLDriver" "$B/MacOS/libnvmtl_translate.dylib" "$B/MacOS/nvmtl-air-dis" \
          "$B/Frameworks/nvmtl/libvulkan_intel.dylib" "$B/Frameworks/nvmtl/libnvmtl_translate.dylib"

# Strip any extended attributes & ad-hoc sign modified codec dylibs + bundle (without touching libvulkan_intel.dylib)
xattr -cr "$STAGE/system-layout/NVMTLDriver.bundle"
for f in libavutil.61.dylib libavcodec.63.dylib libintelxeav1dec.dylib; do
  codesign -f -s - "$B/Frameworks/nvmtl/$f"
done
codesign -f -s - "$STAGE/system-layout/NVMTLDriver.bundle"

# 3. Generate SHA256SUMS matching ssv-install.sh --preflight
(cd "$STAGE" && find system-layout -type f | LC_ALL=C sort | while IFS= read -r f; do shasum -a 256 "$f"; done > SHA256SUMS)

echo "=== Running ssv-install.sh --preflight (read-only) ==="
"$STAGE/ssv-install.sh" --preflight
