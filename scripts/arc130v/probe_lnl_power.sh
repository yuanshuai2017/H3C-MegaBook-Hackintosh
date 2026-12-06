#!/bin/bash
# Read-only hardware power baseline probe for Lunar Lake Arc 130V (IntelXe + IntelXeFB).
# Makes ZERO persistent changes to hardware or disk.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Please run with sudo: sudo $0"; exit 1; }

peek_fb() {
  local name="$1" addr="$2"
  sysctl -w debug.intelxefb_peek="$addr" >/dev/null 2>&1 || { printf "  %-24s (0x%06x): ERR\n" "$name" "$addr"; return; }
  local val
  val="$(sysctl -n debug.intelxefb_peek 2>/dev/null || echo 0)"
  printf "  %-24s (0x%06x) = 0x%08x\n" "$name" "$addr" "$val"
}

dpcd_rd() {
  local name="$1" addr="$2"
  sysctl -w debug.intelxefb_dpcd="$addr" >/dev/null 2>&1 || { printf "  %-28s (0x%04x): ERR\n" "$name" "$addr"; return; }
  local val
  val="$(sysctl -n debug.intelxefb_dpcd 2>/dev/null || echo -1)"
  if [ "$val" -lt 0 ] 2>/dev/null; then
    printf "  %-28s (0x%04x) = AUX_ERR (%s)\n" "$name" "$addr" "$val"
  else
    printf "  %-28s (0x%04x) = 0x%02x\n" "$name" "$addr" "$val"
  fi
}

echo "=== 1. IntelXe GT + Media C6 Power Report (step 18) ==="
sysctl -w debug.intelxe.step=18 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== 2. Media GT Frequency & SLPC Report (step 16) ==="
sysctl -w debug.intelxe.step=16 >/dev/null
sysctl -n debug.intelxe.state

echo ""
echo "=== 3. Media GT & Primary GT Key Power Registers ==="
for reg in 0x138048 0x138108 0x138060 0x380c60 0x38a090 0x38a210; do
  sysctl -w debug.intelxe.mmio_addr="$reg" >/dev/null
  sysctl -w debug.intelxe.step=20 >/dev/null
  printf "  "; sysctl -n debug.intelxe.state | tr -d '\r'
done

echo ""
echo "=== 4. Display 20.00 (xe2lpd) DMC / DC / PowerWell / PSR Registers ==="
peek_fb "HSW_PWR_WELL_CTL1"   0x45400
peek_fb "HSW_PWR_WELL_CTL2"   0x45404
peek_fb "DC_STATE_SEL"        0x45500
peek_fb "DC_STATE_EN"         0x45504
peek_fb "DC_STATE_DEBUG"      0x45520
peek_fb "CDCLK_CTL"           0x46000
peek_fb "DMC_PROGRAM_0"       0x80000
peek_fb "DMC_SSP_BASE"        0x8f000
peek_fb "DMC_HTP_SKL"         0x8f004
peek_fb "DMC_DC5_COUNT"       0x80030
peek_fb "DMC_DC6_COUNT"       0x8002c
peek_fb "EDP_PSR_CTL"         0x60800
peek_fb "EDP_PSR_STATUS"      0x60840
peek_fb "EDP_PSR2_CTL"        0x60900
peek_fb "EDP_PSR2_STATUS"     0x60940
peek_fb "TRANS_DP2_CTL_A"     0x600a0
peek_fb "TRANS_CONF_A"        0x70008
peek_fb "TRANS_DDI_FUNC_A"    0x60400

echo ""
echo "=== 5. eDP OLED Panel DPCD PSR / ALPM / Panel Replay Capabilities ==="
dpcd_rd "DP_RECEIVER_ALPM_CAP"        0x002e
dpcd_rd "DP_PSR_SUPPORT"              0x0070
dpcd_rd "DP_PSR_CAPS"                 0x0071
dpcd_rd "DP_PANEL_REPLAY_CAP_SUPP"    0x00b0
dpcd_rd "DP_PANEL_REPLAY_CAP_SIZE"    0x00b1
dpcd_rd "DP_PANEL_REPLAY_CAP_GRAN_X"  0x00b2
dpcd_rd "DP_PSR_EN_CFG"               0x0170
dpcd_rd "DP_PANEL_REPLAY_CONFIG"      0x01b0
dpcd_rd "DP_RECEIVER_ALPM_CONFIG"     0x0116

echo ""
echo "=== 6. hpmstat & GPU Sensors (3 samples) ==="
for i in 1 2 3; do
  /Users/yuanshuai/Desktop/intel-arc130v/out/hpmstat | head -2
  sysctl -n debug.intelxe.sensors
  sleep 1
done
