#!/bin/bash
# lid-power-test.sh — Pure-battery clamshell (lid-close) S0ix power & PMC test.
# Run ON BATTERY from Terminal:
#   bash /Users/yuanshuai/Desktop/sleep/scripts/lid-power-test.sh
# Then close the lid, wait 10–15+ minutes, open the lid to wake.

set -u
trap '' HUP

LOGDIR="/Users/yuanshuai/Desktop/sleep/logs"
mkdir -p "$LOGDIR"
LOG="$LOGDIR/lid-power-$(date +%Y%m%d-%H%M%S).log"
exec > >(tee -a "$LOG") 2>&1

if ! pmset -g batt | grep -q "discharging"; then
  echo "请先拔掉电源适配器（当前不是纯电池放电状态）："
  pmset -g batt
  exit 1
fi

bat() {
  ioreg -rn AppleSmartBattery | awk -F' = ' -v k="\"$1\"" '$1 ~ k {gsub(/ /,"",$2); print $2; exit}'
}
s0ix_val() {
  ioreg -rd1 -c S0ixStandby -w0 | awk -F' = ' -v k="\"$1\"" '$1 ~ k {gsub(/ /,"",$2); print $2; exit}'
}

c1=$(bat AppleRawCurrentCapacity)
v1=$(bat Voltage)
pct1=$(pmset -g batt | grep -oE '[0-9]+%' | head -1)
sc1=$(s0ix_val "Sleep count")
sc1=${sc1:-0}
t1=$(date +%s)

echo "=== Clamshell S0ix Power Test ==="
echo "Start: $(date)  batt=${pct1}  charge=${c1} mAh  voltage=${v1} mV  S0ix SleepCount=${sc1}"
echo "已记录睡前状态。请立即合上盖子，10–15 分钟后再开盖唤醒（期间请勿插电）..."

# Wait until S0ixStandby Sleep count increments (process freezes during sleep)
while true; do
  sleep 3
  sc2=$(s0ix_val "Sleep count")
  sc2=${sc2:-0}
  if [ "$sc2" -gt "$sc1" ]; then
    break
  fi
done

t_wake=$(date +%s)
echo "检测到已从深度睡眠唤醒 ($(date))，等待 15 秒让电池电量计刷新..."
sleep 15

c2=$(bat AppleRawCurrentCapacity)
v2=$(bat Voltage)
pct2=$(pmset -g batt | grep -oE '[0-9]+%' | head -1)
t2=$(date +%s)

echo ""
echo "End:   $(date)  batt=${pct2}  charge=${c2} mAh  voltage=${v2} mV  S0ix SleepCount=${sc2}"

awk -v c1="$c1" -v c2="$c2" -v v1="$v1" -v v2="$v2" -v t1="$t1" -v t_wake="$t_wake" -v t2="$t2" 'BEGIN{
  dt_total = t2 - t1; if (dt_total < 1) dt_total = 1;
  dt_sleep = t_wake - t1; if (dt_sleep < 1) dt_sleep = 1;
  dmah = c1 - c2;
  vavg = (v1 + v2) / 2.0 / 1000.0;
  wh = dmah / 1000.0 * vavg;
  w_total = wh / (dt_total / 3600.0);
  w_sleep = wh / (dt_sleep / 3600.0);
  printf "Wall elapsed (start->wake): %.1f min (total incl. 15s settle: %.1f min)\n", dt_sleep/60.0, dt_total/60.0;
  printf "Battery used: %d mAh (%.3f Wh, avg %.3f V)\n", dmah, wh, vavg;
  printf "Average power (over start->wake): %.2f W  (over total: %.2f W)\n", w_sleep, w_total;
  if (dt_sleep < 600) print "NOTE: under 10 min; battery gauge quantization makes W rough.";
}'

echo ""
echo "-- XCPM Deep Idle:"
sysctl machdep.xcpm.deep_idle_last_stats machdep.xcpm.deep_idle_total_stats

echo ""
echo "-- S0ixStandby:"
ioreg -rd1 -c S0ixStandby -w0 | grep -E '"(Last|Total|Sleep count|Residency|Wake GPE)'

echo ""
echo "-- PMC LPM Substates (S0i2.0/S0i2.1/S0i2.2) & Key eDP Bits:"
python3 - << 'PYEOF'
import subprocess, re, struct
out = subprocess.check_output(["ioreg", "-rw0", "-c", "S0ixStandby"], text=True)
pages = {}
for name in ["PMC page at halt", "PMC page after halt"]:
    m = re.search(rf'"{name}" = <([0-9a-fA-F]+)>', out)
    if m:
        pages[name] = bytes.fromhex(m.group(1))
if len(pages) == 2:
    b_at, b_af = pages["PMC page at halt"], pages["PMC page after halt"]
    r32 = lambda b, off: struct.unpack_from("<I", b, off - 0x1000)[0]
    slp_d = r32(b_af, 0x193C) - r32(b_at, 0x193C)
    print(f"  SLP_S0 (0x193C) delta : {slp_d} ticks ({slp_d/8197.0:.2f} s @ 8197 Hz)")
    for i, nm in enumerate(["S0i2.0", "S0i2.1", "S0i2.2"]):
        d = r32(b_af, 0x17A0 + i*4) - r32(b_at, 0x17A0 + i*4)
        print(f"  LPM_RES[{i}] {nm:6s} delta: {d} ticks ({d/32768.0:.2f} s @ 32768 Hz)")
    checks = [
        (1, 23, "D2D_DISP_PGD1_PG_STS"),
        (12, 31, "D2D_NOC_DISP_EDP_QACTIVE_REQ_STS_31"),
        (2, 27, "D2D_NOC_PGD2_PG_STS"),
        (12, 6, "VNN_SOC_REQ_STS"),
        (0, 19, "SAF_PLL_OFF_STS"),
        (0, 17, "XTAL_AGGR_OFF_STS"),
    ]
    for idx, bit, lbl in checks:
        la = (r32(b_af, 0x1700 + idx*4) >> bit) & 1
        lv = (r32(b_af, 0x175C + idx*4) >> bit) & 1
        print(f"  {lbl:38s}: LATCHED={la}  LIVE_AFTER={lv}")
else:
    print("  (PMC page dump not present)")
PYEOF

echo ""
echo "-- pmset log (last 6 sleep/wake events):"
pmset -g log | grep -E ' (Sleep|Wake|DarkWake|Failure) ' | tail -6

echo ""
echo "Saved: $LOG"
