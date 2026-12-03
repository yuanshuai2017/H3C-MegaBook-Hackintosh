#!/bin/bash
set -u

HERE="$(cd "$(dirname "$0")" && pwd)"
TS="$(date +%Y%m%d_%H%M%S)"
OUT="$HERE/perf_diag_${TS}.txt"

echo "=== Arc 130V 性能体检脚本 (无需重启, 约 25 秒) ==="
echo "需要 sudo 权限以读取 GPU 任务耗时 (jobtime) 和测试频率锁 (slpc_min)。"
sudo -v || { echo "sudo 失败，退出"; exit 1; }

ORIG_FW_HOLD="$(sysctl -n debug.intelxe.fw_hold 2>/dev/null || echo 0)"
ORIG_JOBTIME="$(sysctl -n debug.intelxe.jobtime 2>/dev/null || echo 0)"
ORIG_SLPC_MIN="$(sysctl -n debug.intelxe.slpc_min 2>/dev/null || echo 0)"

cleanup() {
    sudo sysctl -w debug.intelxe.slpc_min="$ORIG_SLPC_MIN" >/dev/null 2>&1 || true
    sudo sysctl -w debug.intelxe.jobtime="$ORIG_JOBTIME" >/dev/null 2>&1 || true
    sudo sysctl -w debug.intelxe.fw_hold="$ORIG_FW_HOLD" >/dev/null 2>&1 || true
}
trap cleanup EXIT INT TERM

get_flips() {
    sysctl -n debug.nmxaccel_flips 2>/dev/null || echo 0
}

get_disp_boost() {
    sysctl -n debug.intelxe.dump 2>/dev/null | grep -m1 '^disp_boost ' || true
}

get_rb8_and_waits() {
    sysctl -n debug.intelxe.stats 2>/dev/null | grep -E 'TLB round trips|waits:|missed by wait:|jobs:|irqs ' || true
}

{
echo "=== DATE ==="
date
echo "=== BOOT ARGS ==="
nvram boot-args 2>/dev/null || true
echo "=== POWER / THERMAL ==="
pmset -g batt 2>/dev/null || true
pmset -g therm 2>/dev/null || true
echo "=== CURRENT DISPLAY MODE ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -A 16 "Displays:" || true
echo "=== CPU INFO ==="
sysctl hw.ncpu hw.activecpu hw.physicalcpu hw.logicalcpu machdep.cpu.brand_string 2>/dev/null || true
echo "=== NVMTL LOG CHECK ==="
ls -lh /tmp/nvmtl.log 2>/dev/null || echo "no /tmp/nvmtl.log (good)"
echo "=== INTELXE TUNABLES ==="
sysctl debug.intelxe.tlb_inring debug.intelxe.bind_async debug.intelxe.direct \
       debug.intelxe.slpc_min debug.intelxe.slpc_max debug.intelxe.slpc_profile \
       debug.intelxe.gucrc debug.intelxe.fw_hold debug.intelxe.jobtime 2>/dev/null || true
} > "$OUT"

echo ""
echo "================================================================"
echo ">>> [阶段 1/2 - 10 秒] 默认动态调频测试"
echo "    请现在开始：连续快速拖动一个窗口（如访达/系统设置），顺便打开一个 App！"
echo "================================================================"
sleep 1

sudo sysctl -w debug.intelxe.fw_hold=1 debug.intelxe.jobtime=0 >/dev/null 2>&1 || true
sudo sysctl -w debug.intelxe.jobtime=1 >/dev/null 2>&1 || true

F1_START="$(get_flips)"
{
echo ""
echo "================ PHASE 1: DEFAULT SLPC (10s) ================"
echo "--- BEFORE ---"
echo "flips=$F1_START"
get_disp_boost
get_rb8_and_waits
echo "--- LIVE SENSORS (20 x 0.5s) ---"
} >> "$OUT"

# Background CPU snapshot during active dragging
top -l 3 -s 3 -n 12 -o cpu > /tmp/perf_diag_top1.txt 2>/dev/null &
TOP_PID=$!

for i in $(seq 1 20); do
    printf "  [%2d/20] %s\n" "$i" "$(sysctl -n debug.intelxe.sensors 2>/dev/null)" | tee -a "$OUT"
    sleep 0.5
done

wait "$TOP_PID" 2>/dev/null || true
F1_END="$(get_flips)"
F1_DELTA=$((F1_END - F1_START))

{
echo "--- AFTER PHASE 1 ---"
echo "flips_start=$F1_START flips_end=$F1_END delta_flips_10s=$F1_DELTA (~$((F1_DELTA / 10)) flips/s)"
get_disp_boost
get_rb8_and_waits
echo "--- JOBTIME STATS (PHASE 1) ---"
sysctl -n debug.intelxe.jobtime_stats 2>/dev/null || true
echo "--- TOP CPU SNAPSHOT (PHASE 1) ---"
tail -n 35 /tmp/perf_diag_top1.txt 2>/dev/null || true
} >> "$OUT"
rm -f /tmp/perf_diag_top1.txt

echo ""
echo "================================================================"
echo ">>> [阶段 2/2 - 8 秒] 临时锁定核显下限 1850 MHz (slpc_min=1850)"
echo "    请继续快速拖动窗口 8 秒，体会和刚才流畅度有没有差别！"
echo "================================================================"
sleep 1

sudo sysctl -w debug.intelxe.slpc_min=1850 debug.intelxe.jobtime=0 >/dev/null 2>&1 || true
sudo sysctl -w debug.intelxe.jobtime=1 >/dev/null 2>&1 || true

F2_START="$(get_flips)"
{
echo ""
echo "================ PHASE 2: SLPC_MIN=1850 MHz (8s) ================"
echo "--- BEFORE ---"
echo "flips=$F2_START"
get_disp_boost
get_rb8_and_waits
echo "--- LIVE SENSORS (16 x 0.5s) ---"
} >> "$OUT"

for i in $(seq 1 16); do
    printf "  [%2d/16] %s\n" "$i" "$(sysctl -n debug.intelxe.sensors 2>/dev/null)" | tee -a "$OUT"
    sleep 0.5
done

F2_END="$(get_flips)"
F2_DELTA=$((F2_END - F2_START))

{
echo "--- AFTER PHASE 2 ---"
echo "flips_start=$F2_START flips_end=$F2_END delta_flips_8s=$F2_DELTA (~$((F2_DELTA / 8)) flips/s)"
get_disp_boost
get_rb8_and_waits
echo "--- JOBTIME STATS (PHASE 2) ---"
sysctl -n debug.intelxe.jobtime_stats 2>/dev/null || true
} >> "$OUT"

# Restore sysctls immediately
cleanup

echo ""
echo ">>> [收尾] 测量 Metal 进程启动耗时（2 次 mtl_smoke，约 2 秒）..."
STAGE="/tmp/lnl_mtl_tests"
if [ ! -x "$STAGE/tests/mtl_smoke" ] && [ -f "$HERE/payload.tar" ]; then
    rm -rf "$STAGE" && mkdir -p "$STAGE"
    tar -xf "$HERE/payload.tar" -C "$STAGE" tests >/dev/null 2>&1 || true
    chmod +x "$STAGE/tests/"* 2>/dev/null || true
fi

{
echo ""
echo "================ PHASE 3: METAL PROCESS INIT LATENCY ================"
if [ -x "$STAGE/tests/mtl_smoke" ]; then
    for r in 1 2; do
        echo "--- mtl_smoke run $r ---"
        ( /usr/bin/time -p "$STAGE/tests/mtl_smoke" ) 2>&1 || true
    done
else
    echo "mtl_smoke not found"
fi
echo ""
echo "================ FULL VRAM & STATS SNAPSHOT ================"
sysctl debug.intelxe.sensors 2>/dev/null || true
sysctl debug.nmxaccel_flips debug.nmxaccel_flip_refused debug.nmxaccel_scanout_copies debug.nmxaccel_gamma_loads 2>/dev/null || true
} >> "$OUT"

cp "$OUT" "/Users/Shared/arc130v_logs/" 2>/dev/null || true

echo ""
echo "================================================================"
echo "完成！已恢复所有临时 sysctl 参数。"
echo "结果已保存到: $OUT"
echo "================================================================"
