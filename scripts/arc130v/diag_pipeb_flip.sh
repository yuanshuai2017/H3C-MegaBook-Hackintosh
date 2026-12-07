#!/bin/bash
# Read-only diagnostic for Pipe B stuck-frame flip bug (no modifications, no reboot).
set -euo pipefail
echo "=== 1. NMXAccel heads ==="
sudo sysctl -n debug.nmxaccel_heads || true
echo ""
echo "=== 2. Kernel dmesg: IntelXeFB / second pipe / nmx scan-out ==="
sudo dmesg | grep -E "IntelXeFB|second pipe|nmx:|scan-out|reclaimed|ggtt:" | tail -n 80 || true
echo ""
echo "=== 3. Pipe B live plane registers (PLANE_CTL_1_B 0x71180, STRIDE 0x71188, SIZE 0x71190, SURF 0x7119C, SURFLIVE 0x711AC) ==="
peek() {
  sudo sysctl -w debug.intelxefb_peek="$1" >/dev/null
  printf "  0x%05X = 0x%08X\n" "$1" "$(sudo sysctl -n debug.intelxefb_peek)"
}
peek 0x71180
peek 0x71188
peek 0x71190
peek 0x7119C
peek 0x711AC
echo ""
echo "=== 4. Pipe B live scan-out check (move mouse on external monitor during next 2s if possible) ==="
for i in 1 2 3 4 5; do
  sudo sysctl -w debug.intelxefb_peek=0x7119C >/dev/null; s=$(sudo sysctl -n debug.intelxefb_peek)
  sudo sysctl -w debug.intelxefb_peek=0x711AC >/dev/null; l=$(sudo sysctl -n debug.intelxefb_peek)
  printf "  t=%d SURF=0x%08X SURFLIVE=0x%08X\n" "$i" "$s" "$l"
  sleep 0.3
done
