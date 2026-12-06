#!/bin/bash
set -euo pipefail
ROOT="/Users/yuanshuai/Desktop/intel-arc130v"

echo "=== [1/3] Baseline (surfvram_ccs=0, uncompressed Tile4) ==="
sudo sysctl debug.intelxe.surfvram_ccs=0
"$ROOT/out/svccs_bench"

echo ""
echo "=== [2/3] Enable Shared Tile4 + Flat-CCS (surfvram_ccs=1) ==="
sudo sysctl debug.intelxe.surfvram_ccs=1
"$ROOT/out/svccs_bench"
"$ROOT/out/svccs_bench"

echo ""
echo "=== [3/3] Live surfvram_stats + Flat-CCS + Error Counters ==="
sysctl -n debug.intelxe.surfvram_stats | head -3
sysctl -n debug.intelxe.dump | grep "sys_flat_ccs:"
sysctl -n debug.intelxe.stats | grep -E "CAT errors|bans |page faults"
echo ""
echo "(surfvram_ccs=1 is now ACTIVE live! Open Safari/Finder/scroll windows/take a screenshot to verify visuals."
echo " If anything looks wrong, turn off immediately with: sudo sysctl debug.intelxe.surfvram_ccs=0)"
