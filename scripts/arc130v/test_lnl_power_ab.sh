#!/bin/bash
# Safe step-by-step live A/B test for LNL Media VCS0 PG, Display DC5/DC6, and eDP PSR1.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Please run with sudo: sudo $0"; exit 1; }

echo "=== [1/4] Media GT POWERGATE_ENABLE & RC6/MC6 (step 18) ==="
sysctl -w debug.intelxe.step=18 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== [2/4] Baseline (dc=0, psr=0) ==="
sysctl -n debug.intelxefb_dmcinfo
/Users/yuanshuai/Desktop/intel-arc130v/out/hpmstat | head -2

echo ""
echo "=== [3/4] Enable DC6 (debug.intelxefb_dc=2, psr=0) ==="
sysctl -w debug.intelxefb_dc=2
sleep 2
sysctl -n debug.intelxefb_dmcinfo
/Users/yuanshuai/Desktop/intel-arc130v/out/hpmstat | head -2

echo ""
echo "=== [4/5] Enable PSR1 link-standby (debug.intelxefb_psr=1) — keep mouse still 3s ==="
sysctl -w debug.intelxefb_psr=1
sleep 3
sysctl -n debug.intelxefb_dmcinfo
/Users/yuanshuai/Desktop/intel-arc130v/out/hpmstat | head -2

echo ""
echo "=== [5/5] Enable PSR1 link-off (debug.intelxefb_psr=2) — keep mouse still 3s ==="
sysctl -w debug.intelxefb_psr=2
sleep 3
sysctl -n debug.intelxefb_dmcinfo
/Users/yuanshuai/Desktop/intel-arc130v/out/hpmstat | head -2
echo ""
echo "(Done! PSR1=2 & DC6=2 are active now. To turn off: sudo sysctl debug.intelxefb_psr=0 debug.intelxefb_dc=0)"
