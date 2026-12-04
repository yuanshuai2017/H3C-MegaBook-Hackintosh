#!/usr/bin/env bash
set -euo pipefail

BASE="/Users/yuanshuai/Desktop/Audio"
SRC="${BASE}/AppleALC"
MKS="${BASE}/downloads/MacKernelSDK-master"
LILU="${BASE}/downloads/Lilu/Lilu"
BUILD="${BASE}/build_custom"
KEXT="${BUILD}/AppleALC.kext"

rm -rf "${BUILD}"
mkdir -p "${BUILD}/obj" "${KEXT}/Contents/MacOS"

# Generate AppleALC_info.c (same as Xcode kext build)
cat << 'KMODEOF' > "${BUILD}/obj/AppleALC_info.c"
#include <mach/mach_types.h>

extern kern_return_t _start(kmod_info_t *ki, void *data);
extern kern_return_t _stop(kmod_info_t *ki, void *data);
extern kern_return_t AppleALC_kern_start(kmod_info_t *ki, void *data);
extern kern_return_t AppleALC_kern_stop(kmod_info_t *ki, void *data);

__attribute__((visibility("default"))) KMOD_EXPLICIT_DECL(as.vit9696.AppleALC, "1.9.9", _start, _stop)
__private_extern__ kmod_start_func_t *_realmain = AppleALC_kern_start;
__private_extern__ kmod_stop_func_t *_antimain = AppleALC_kern_stop;
__private_extern__ int _kext_apple_cc = __APPLE_CC__;
KMODEOF

COMMON_FLAGS=(
  -target x86_64-apple-macos10.12
  -mkernel
  -nostdinc
  -fno-builtin
  -fno-common
  -fapple-kext
  -fno-exceptions
  -fno-rtti
  -O2
  -fvisibility=hidden
  -DPRODUCT_NAME=AppleALC
  -DMODULE_VERSION=1.9.9
  -DHAVE_ANALOG_AUDIO=1
  -DLILU_KEXTPATCH_SUPPORT=1
  -DLILU_COMPRESSION_SUPPORT=1
  -DKERNEL
  -DKERNEL_PRIVATE
  -DDRIVER_PRIVATE
  -DAPPLE
  -DNeXT
  -I"${MKS}/Headers"
  -I"${MKS}/Headers/bsd"
  -I"${LILU}"
  -I"${SRC}/AppleALC"
  -I"${SRC}/AppleALC/ALCUserClient"
  -I"${SRC}/AppleALC/ALCUserClientProvider"
)

echo "[1/3] Compiling C/C++ sources..."
clang "${COMMON_FLAGS[@]}" -c "${BUILD}/obj/AppleALC_info.c" -o "${BUILD}/obj/AppleALC_info.o"

CPP_FILES=(
  "${LILU}/Library/plugin_start.cpp"
  "${SRC}/AppleALC/kern_start.cpp"
  "${SRC}/AppleALC/kern_alc.cpp"
  "${SRC}/AppleALC/kern_resources.cpp"
  "${SRC}/AppleALC/ALCUserClient/ALCUserClient.cpp"
  "${SRC}/AppleALC/ALCUserClientProvider/ALCUserClientProvider.cpp"
)

OBJS=("${BUILD}/obj/AppleALC_info.o")
for f in "${CPP_FILES[@]}"; do
  name="$(basename "$f" .cpp)"
  echo "  CC $name.cpp"
  clang++ "${COMMON_FLAGS[@]}" -std=c++14 -c "$f" -o "${BUILD}/obj/${name}.o"
  OBJS+=("${BUILD}/obj/${name}.o")
done

echo "[2/3] Linking AppleALC.kext..."
clang++ \
  -target x86_64-apple-macos10.12 \
  -mkernel \
  -nostdlib \
  -Xlinker -kext \
  -Wl,-undefined,dynamic_lookup \
  -o "${KEXT}/Contents/MacOS/AppleALC" \
  "${OBJS[@]}" \
  "${MKS}/Library/x86_64/libkmod.a"

strip -S -x "${KEXT}/Contents/MacOS/AppleALC"

echo "[3/3] Creating Info.plist (merging PinConfigs with H3C MegaBook 14 Layout 24)..."
python3 - << 'PYEOF'
import plistlib
with open("/Users/yuanshuai/Desktop/Audio/downloads/applealc/AppleALC.kext/Contents/Info.plist", "rb") as f:
    p = plistlib.load(f)
with open("/Users/yuanshuai/Desktop/Audio/AppleALC/Resources/PinConfigs.kext/Contents/Info.plist", "rb") as f:
    pc = plistlib.load(f)

p["CFBundleShortVersionString"] = "1.9.9"
p["CFBundleVersion"] = "1.9.9"
p["IOKitPersonalities"]["as.vit9696.AppleALC"]["HDAConfigDefault"] = pc["IOKitPersonalities"]["as.vit9696.AppleALC"]["HDAConfigDefault"]

with open("/Users/yuanshuai/Desktop/Audio/build_custom/AppleALC.kext/Contents/Info.plist", "wb") as f:
    plistlib.dump(p, f, sort_keys=False)

h3c = [x for x in p["IOKitPersonalities"]["as.vit9696.AppleALC"]["HDAConfigDefault"] if x.get("CodecID") == 0x10ec0897 and x.get("LayoutID") == 24]
print("Verified H3C MegaBook 14 PinConfigs entry in Info.plist:", len(h3c), "entry, Comment:", h3c[0]["Comment"])
PYEOF

plutil -lint "${KEXT}/Contents/Info.plist"
file "${KEXT}/Contents/MacOS/AppleALC"
ls -lh "${KEXT}/Contents/MacOS/AppleALC"
