#!/bin/bash
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
TS="$(date +%Y%m%d_%H%M%S)"
OUT="$HERE/test_hybridpm_${TS}.txt"

echo "=== HybridPM (Lunar Lake 0xBD) + 功耗/帧率体检 ==="
echo "提示：开机满 25 秒后再跑此脚本（HybridPM 会在开机 20 秒后启用）。"
sudo -v || { echo "sudo 失败，退出"; exit 1; }

cp -f "$HERE/hpmstat" /tmp/hpmstat
chmod +x /tmp/hpmstat
xattr -d com.apple.quarantine /tmp/hpmstat 2>/dev/null || true

ORIG_EPP="$(sysctl -n debug.hybridpm.epp 2>/dev/null || echo "")"
cleanup() {
    if [ -n "$ORIG_EPP" ]; then
        sudo sysctl -w debug.hybridpm.epp="$ORIG_EPP" >/dev/null 2>&1 || true
    fi
}
trap cleanup EXIT INT TERM

{
echo "=== DATE ==="
date
echo "=== POWER ==="
pmset -g batt 2>/dev/null || true
echo "=== DISPLAY MODE ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -A 14 "Displays:" || true
echo "=== LOADED KEXTS ==="
kmutil showloaded 2>/dev/null | grep -iE 'lilu|hybridpm|intelxe|nmx' || true
echo "=== HYBRIDPM SYSCTLS ==="
sysctl debug.hybridpm 2>/dev/null || true
echo "=== HPMSTAT IDLE (3 x 1s, default epp) ==="
/tmp/hpmstat 1000 3 2>&1 || true
echo "=== GPU SENSORS AT IDLE ==="
sysctl debug.intelxe.sensors 2>/dev/null || true
} | tee "$OUT"

echo ""
echo "================================================================"
echo ">>> [测试 1/2 - 10 秒] 请连续快速拖动窗口，顺手打开一个 App！"
echo "================================================================"
sleep 1

F1_START="$(sysctl -n debug.nmxaccel_flips 2>/dev/null || echo 0)"
{
echo ""
echo "================ ACTIVE TEST (10s, default epp) ================"
echo "flips_start=$F1_START"
} >> "$OUT"

top -l 3 -s 3 -n 8 -o cpu > /tmp/hpm_top.txt 2>/dev/null &
TOP_PID=$!

for i in $(seq 1 5); do
    echo "--- sample $i/5 ---" | tee -a "$OUT"
    /tmp/hpmstat 1000 1 2>&1 | tee -a "$OUT"
    sysctl -n debug.intelxe.sensors 2>/dev/null | sed 's/^/  GPU: /' | tee -a "$OUT"
    sleep 1
done

wait "$TOP_PID" 2>/dev/null || true
F1_END="$(sysctl -n debug.nmxaccel_flips 2>/dev/null || echo 0)"
F1_DELTA=$((F1_END - F1_START))

{
echo "flips_end=$F1_END delta_flips_10s=$F1_DELTA (~$((F1_DELTA / 10)) flips/s)"
echo "--- TOP SNAPSHOT ---"
tail -n 25 /tmp/hpm_top.txt 2>/dev/null || true
} | tee -a "$OUT"
rm -f /tmp/hpm_top.txt

if [ -n "$ORIG_EPP" ]; then
    echo ""
    echo "================================================================"
    echo ">>> [测试 2/2 - 6 秒] 临时切换 epp=128（平衡档），请继续拖动窗口 6 秒！"
    echo "================================================================"
    sudo sysctl -w debug.hybridpm.epp=128 >/dev/null 2>&1 || true
    sleep 1
    F2_START="$(sysctl -n debug.nmxaccel_flips 2>/dev/null || echo 0)"
    {
    echo ""
    echo "================ ACTIVE TEST (6s, epp=128) ================"
    echo "flips_start=$F2_START"
    } >> "$OUT"
    for i in $(seq 1 3); do
        echo "--- epp=128 sample $i/3 ---" | tee -a "$OUT"
        /tmp/hpmstat 1000 1 2>&1 | tee -a "$OUT"
        sysctl -n debug.intelxe.sensors 2>/dev/null | sed 's/^/  GPU: /' | tee -a "$OUT"
        sleep 1
    done
    F2_END="$(sysctl -n debug.nmxaccel_flips 2>/dev/null || echo 0)"
    F2_DELTA=$((F2_END - F2_START))
    echo "flips_end=$F2_END delta_flips_6s=$F2_DELTA (~$((F2_DELTA / 6)) flips/s)" | tee -a "$OUT"
fi

cleanup
cp "$OUT" "/Users/Shared/arc130v_logs/" 2>/dev/null || true
echo ""
echo "================================================================"
echo "完成！结果保存在: $OUT"
echo "================================================================"
