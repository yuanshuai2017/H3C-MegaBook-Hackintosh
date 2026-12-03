#!/bin/bash
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
TS="$(date +%Y%m%d_%H%M%S)"
OUT="$HERE/test_ui_v4_${TS}.txt"
STAGE="/tmp/lnl_mtl_tests"
rm -rf "$STAGE" && mkdir -p "$STAGE"
tar -xf "$HERE/payload.tar" -C "$STAGE" tests
chmod +x "$STAGE/tests/"*

{
echo "=== DATE ==="
date
echo "=== BOOT ARGS ==="
nvram boot-args 2>/dev/null || true
echo "=== LOADED KEXTS ==="
kmutil showloaded 2>/dev/null | grep -iE 'intelxe|nmx' || true
echo "=== DISPLAYS ==="
system_profiler SPDisplaysDataType 2>/dev/null || true
echo "=== COREDISPLAY / WINDOWSERVER MODES (list_modes) ==="
"$STAGE/tests/list_modes" 2>&1 || true
echo "=== IOREG INTELXEFB & DISPLAY ==="
ioreg -lw0 -r -c IntelXeFramebuffer 2>/dev/null | grep -E 'IntelXeFB|IOFBScalerInfo|IOFBTimingRange|DisplayVendorID|DisplayProductID|IODisplayConnectFlags|IODisplayEDID|NVRMTiming' | head -n 45 || true
echo "=== HIDPI STATUS ==="
sh "$HERE/hidpi_lnl.sh" 2>/dev/null || true
echo "=== NMXACCEL & AGDC SYSCTLS ==="
sysctl debug.nmxaccelfb debug.nmxaccel_iop debug.nmxaccel_flip debug.nmxaccel_flips \
       debug.nmxaccel_flip_refused debug.nmxaccel_scanout_copies \
       debug.nmxaccel_gamma debug.nmxaccel_gamma_loads debug.nmxagdc_gamma 2>/dev/null || true
echo "=== INTELXEFB BOOT LOG (edid/modes/cdclk/scaler/timings) ==="
log show --last 15m --predicate 'sender == "IntelXeFB"' --style compact 2>/dev/null | grep -iE 'Lunar Lake|pipe A|edid|modes|cdclk|scaler|IOFBTimingRange|detailed timings|timing |mode 0x|scan-out slot|guard' | head -n 90 || true
echo ""
echo "=== [TEST 1] mtl_props ==="
"$STAGE/tests/mtl_props" 2>&1 || echo "mtl_props rc=$?"
echo "=== [TEST 2] mtl_smoke ==="
"$STAGE/tests/mtl_smoke" 2>&1 || echo "mtl_smoke rc=$?"
} | tee "$OUT"

cp "$OUT" "/Users/Shared/arc130v_logs/" 2>/dev/null || true
if [ -x /usr/local/bin/arc130v-autolog.sh ]; then
    sudo /usr/local/bin/arc130v-autolog.sh --now 2>/dev/null || true
fi
echo ""
echo "Saved log to: $OUT"
