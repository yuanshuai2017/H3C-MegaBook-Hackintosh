#!/bin/bash
set -euo pipefail

OUT=/Users/yuanshuai/Desktop/intel-arc130v/out
CLIP="$OUT/test_1080p.mp4"

echo "=== 1. Bring up Media GT 20.00 (step=14) ==="
sudo sysctl -w debug.intelxe.step=14 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== 2. Media GT frequency & SLPC status (step=16) ==="
sudo sysctl -w debug.intelxe.step=16 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== 3. VCS0 first batch smoke test (step=15) ==="
sudo sysctl -w debug.intelxe.step=15 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== 4. Enable debug.intelxe.video=1 & query VideoToolbox decoders ==="
sudo sysctl -w debug.intelxe.video=1 >/dev/null
VT_INTELXE_METAL=1 "$OUT/vtq" avc1
VT_INTELXE_METAL=1 "$OUT/vtq" av01
VT_INTELXE_METAL=1 "$OUT/vtq" vp09

echo ""
echo "=== 5. Real VideoToolbox H.264 1080p hardware decode (60 frames) ==="
echo "--- Before VCS stats ---"
sysctl -n debug.intelxe.vcs
echo "--- HW decode (IntelXe VCS0) ---"
VT_INTELXE_METAL=1 "$OUT/vtdec" "$CLIP" 60 --md5 > /tmp/vtdec_hw.txt
head -n 8 /tmp/vtdec_hw.txt
tail -n 3 /tmp/vtdec_hw.txt
echo "--- After VCS stats ---"
sysctl -n debug.intelxe.vcs

echo ""
echo "=== 6. Bit-exactness check vs Apple software decoder ==="
NVMTL_NO_INTELXEDEC=1 VTDEC_NOSPEC=1 "$OUT/vtdec" "$CLIP" 60 --md5 > /tmp/vtdec_sw.txt
grep '^ frame ' /tmp/vtdec_hw.txt | awk '{print $2, $4, $5, $6, $7, $8, $9}' > /tmp/md5_hw.txt
grep '^ frame ' /tmp/vtdec_sw.txt | awk '{print $2, $4, $5, $6, $7, $8, $9}' > /tmp/md5_sw.txt
if diff -u /tmp/md5_hw.txt /tmp/md5_sw.txt > /tmp/md5_diff.txt; then
  echo "BIT_EXACT: ALL $(wc -l < /tmp/md5_hw.txt | tr -d ' ') FRAMES MATCH SOFTWARE DECODER!"
else
  echo "MD5_DIFF (first 10 lines):"
  head -n 10 /tmp/md5_diff.txt
fi

echo ""
echo "=== 7. Kernel stats & Media G2H / TLB health ==="
sysctl -n debug.intelxe.stats | grep -E "G2H|TLB|bans|CAT|fault|timeout|reset" || true
sudo sysctl -n debug.intelxe.g2h || true
