#!/bin/bash
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo $0"; exit 1; }

peek() {
    local name="$1" off="$2" val
    if sysctl -w debug.intelxefb_peek="$((off))" >/dev/null 2>&1; then
        val=$(sysctl -n debug.intelxefb_peek 2>/dev/null || echo "ERR")
    else
        val="ERR"
    fi
    if [ "$val" != "ERR" ] && [[ "$val" =~ ^-?[0-9]+$ ]]; then
        printf "  %-26s (0x%06x) = 0x%08x\n" "$name" "$((off))" "$((val & 0xFFFFFFFF))"
    else
        printf "  %-26s (0x%06x) = %s\n" "$name" "$((off))" "$val"
    fi
}

dpcd_range() {
    local label="$1" start="$2" count="$3"
    printf "  %-22s (0x%04x +%2d):" "$label" "$((start))" "$count"
    for ((i=0; i<count; i++)); do
        local a=$((start + i))
        local v="XX"
        if sysctl -w debug.intelxefb_dpcd="$a" >/dev/null 2>&1; then
            local raw=$(sysctl -n debug.intelxefb_dpcd 2>/dev/null || echo "-1")
            if [[ "$raw" =~ ^-?[0-9]+$ ]] && [ "$raw" -ge 0 ]; then
                v=$(printf "%02x" "$((raw & 0xFF))")
            fi
        fi
        printf " %s" "$v"
    done
    printf "\n"
}

echo "=== 1. Display Core / CDCLK / Power Wells / DC / DBUF / MBUS ==="
peek DSSM                    0x51004
peek CDCLK_CTL               0x46000
peek CDCLK_SQUASH_CTL        0x46008
peek CDCLK_PLL_ENABLE        0x46070
peek HSW_PWR_WELL_CTL1       0x45400
peek HSW_PWR_WELL_CTL2       0x45404
peek DC_STATE_SEL            0x45500
peek DC_STATE_EN             0x45504
peek DC_STATE_DEBUG          0x45520
peek PMDEMAND_REQ0           0x45230
peek PMDEMAND_REQ1           0x45234
peek DBUF_CTL_S0             0x45008
peek DBUF_CTL_S1             0x44FE8
peek DBUF_CTL_S2             0x44300
peek DBUF_CTL_S3             0x44304
peek MBUS_CTL                0x4438C
peek MBUS_ABOX_CTL0          0x45038
peek MBUS_ABOX_CTL1          0x45048
peek MBUS_ABOX_CTL2          0x4504C

echo ""
echo "=== 2. eDP Panel Power Sequencer (PPS0 / PPS1) ==="
peek PP_STATUS_0             0xC7200
peek PP_CONTROL_0            0xC7204
peek PP_ON_DELAYS_0          0xC7208
peek PP_OFF_DELAYS_0         0xC720C
peek PP_STATUS_1             0xC7300
peek PP_CONTROL_1            0xC7304
peek PP_ON_DELAYS_1          0xC7308
peek PP_OFF_DELAYS_1         0xC730C

echo ""
echo "=== 3. DDI A / Port A (Xe2_LPD PICA 0x16FA00) / DP_TP_CTL ==="
peek DDI_BUF_CTL_A           0x64000
peek DDI_CLK_VALFREQ_A       0x64030
peek PORT_BUF_CTL1_A_LNL     0x16FA00
peek PORT_BUF_CTL2_A_LNL     0x16FA04
peek PORT_BUF_CTL3_A_LNL     0x16FA08
peek PORT_M2P_MSGBUS_A_L0    0x16FA40
peek PORT_M2P_MSGBUS_A_L1    0x16FA44
peek PORT_P2M_MSGBUS_A_L0    0x16FA48
peek PORT_P2M_MSGBUS_A_L1    0x16FA4C
peek PORT_MSGBUS_TIMER_A_L0  0x16FA58
peek PORT_MSGBUS_TIMER_A_L1  0x16FA5C
peek PORT_CLOCK_CTL_A_LNL    0x16FA60
peek DP_TP_CTL_A             0x60540
peek DP_TP_STATUS_A          0x60544
peek CHICKEN_TRANS_A_D14     0x604E0
peek PIPE_CHICKEN_A          0x70038

echo ""
echo "=== 4. Pipe A / Transcoder A Timings & Link M/N ==="
peek TRANSCONF_A             0x70008
peek TRANS_DDI_FUNC_CTL_A    0x60400
peek TRANS_DDI_FUNC_CTL2_A   0x60404
peek TRANS_MSA_MISC_A        0x60410
peek HTOTAL_A                0x60000
peek HBLANK_A                0x60004
peek HSYNC_A                 0x60008
peek VTOTAL_A                0x6000C
peek VBLANK_A                0x60010
peek VSYNC_A                 0x60014
peek PIPESRC_A               0x6001C
peek TRANS_DATA_M1_A         0x60030
peek TRANS_DATA_N1_A         0x60034
peek TRANS_LINK_M1_A         0x60040
peek TRANS_LINK_N1_A         0x60044
peek PIPE_MISC_A             0x70030
peek PIPE_MISC2_A            0x7002C
peek PIPE_MBUS_DBOX_A        0x7003C
peek WM_LINETIME_A           0x45270

echo ""
echo "=== 5. Pipe A DSC 1.2 (PIPE_DSS_CTL + Pipe A DSC0/DSC1 PPS 0x78070/0x78170) ==="
peek PIPE_DSS_CTL1_A         0x78000
peek PIPE_DSS_CTL2_A         0x78004
peek PIPE_DSS_CTL3_A         0x78008
echo "  -- Pipe A DSC0 PPS (0x78070..0x780B8) --"
for ((o=0x78070; o<=0x780B8; o+=4)); do
    peek "$(printf 'DSC0_PPS%02d' $(((o - 0x78070)/4)))" "$o"
done
echo "  -- Pipe A DSC1 PPS (0x78170..0x781B8) --"
for ((o=0x78170; o<=0x781B8; o+=4)); do
    peek "$(printf 'DSC1_PPS%02d' $(((o - 0x78170)/4)))" "$o"
done

echo ""
echo "=== 6. eDP DPCD Caps, Active Link, FEC, DSC, PSR, Power ==="
dpcd_range "DPCD_CAPS"       0x0000 16
dpcd_range "EDP_CAPS"        0x000D 3
dpcd_range "DSC_CAPS"        0x0060 16
dpcd_range "PSR_CAPS"        0x0070 4
dpcd_range "FEC_CAP"         0x0090 2
dpcd_range "LINK_CFG"        0x0100 12
dpcd_range "EDP_RATE_SET"    0x0115 2
dpcd_range "FEC_CFG"         0x0120 2
dpcd_range "DSC_EN"          0x0160 2
dpcd_range "PSR_EN"          0x0170 2
dpcd_range "LANE_STATUS"     0x0202 6
dpcd_range "SET_POWER"       0x0600 1
dpcd_range "EDP_LINK_RATES"  0x0010 16
