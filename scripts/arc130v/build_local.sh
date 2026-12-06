#!/bin/bash
# Build IntelXe.kext + IntelXeFB.kext + HybridPM.kext + NVMTLDriver + host tests locally on macOS.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
REPO="$ROOT/intel-gpu-macos-driver"
DEPS="$ROOT/deps"
OUT="$ROOT/out"
SDK="$(xcrun --show-sdk-path)"
mkdir -p "$OUT"

echo "=== [1/5] Parity check & host unit tests ==="
python3 "$REPO/tools/parity/devices.py"
(
  cd "$REPO/kernel/IntelXe/tests"
  clang++ -std=c++17 -Wall -Wextra -Werror flatccs_test.cpp -o "$OUT/flatccs_test" && "$OUT/flatccs_test"
  clang++ -std=c++17 -Wall -Wextra -I.. -I../uapi sensors_test.cpp -o "$OUT/sensors_test" && "$OUT/sensors_test"
  clang++ -std=c++17 -Wall -Wextra -I.. -I../uapi platform_test.cpp ../xe_platform.cpp -o "$OUT/platform_test" && "$OUT/platform_test"
  clang++ -std=c++17 -Wall -Wextra -I.. -I../uapi uapi_test.cpp ../xe_uapi_args.cpp -o "$OUT/uapi_test" && "$OUT/uapi_test"
)
clang++ -std=c++17 -Wall -Wextra -Werror "$REPO/kernel/IntelXeFB/tests/backlight_test.cpp" -o "$OUT/backlight_test" && "$OUT/backlight_test"
clang++ -std=c++17 -Wall -Wextra -Werror "$REPO/kernel/IntelXeFB/tests/dmc_test.cpp" -o "$OUT/dmc_test" && "$OUT/dmc_test" "$DEPS/firmware/xe2lpd_dmc.bin"
clang -std=c11 -Wall -Wextra -Werror "$REPO/nullmoth/plugin/tests/svpark_test.c" -o "$OUT/svpark_test" && "$OUT/svpark_test"
clang -std=c11 -Wall -Wextra -Werror "$REPO/nullmoth/plugin/tests/isync_test.c" -o "$OUT/isync_test" && "$OUT/isync_test"
clang -std=c11 -O2 -Wall -Wextra -Werror "$REPO/nullmoth/plugin/tests/fetchorder_test.c" -o "$OUT/fetchorder_test" -lm && "$OUT/fetchorder_test"

echo "=== [2/5] Building IntelXe.kext + IntelXeFB.kext ==="
python3 "$REPO/kernel/IntelXe/build.py" --output "$OUT" --sdk "$DEPS/external/MacKernelSDK" --firmware "$DEPS/firmware"

echo "=== [3/5] Building HybridPM.kext ==="
python3 "$REPO/kernel/HybridPM/build.py" --output "$OUT" --sdk "$DEPS/external/MacKernelSDK" --lilu "$DEPS/external/Lilu"

echo "=== [4/5] Building NVMTLDriver (RELEASE -O2) ==="
xcrun --sdk "$SDK" clang -isysroot "$SDK" -arch x86_64 -mmacosx-version-min=15.0 -bundle -fobjc-arc -O2 \
  -DNVMTL_RELEASE=1 -Wno-protocol -Wno-incomplete-implementation -Werror=unguarded-availability-new \
  -I"$DEPS/vk_headers" -o "$OUT/NVMTLDriver" "$REPO/nullmoth/plugin/NVMTLDevice.m" \
  -framework Foundation -framework Metal -framework IOSurface -framework IOKit -framework CoreFoundation
codesign -f -s - "$OUT/NVMTLDriver"

echo "=== [5/5] Done! Artifacts in $OUT ==="
ls -lh "$OUT/IntelXe.kext" "$OUT/IntelXeFB.kext" "$OUT/HybridPM.kext" "$OUT/NVMTLDriver"
