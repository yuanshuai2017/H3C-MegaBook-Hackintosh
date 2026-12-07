#!/bin/bash
# External display HiDPI setup for IntelXeFramebufferPipe (Pipe B / Type-C DP Alt Mode).
# Generates standard Apple Retina scale-resolutions (exact 4-format HiDPI flags including 0x00200000
# + target-default-ppmm, matching hidpi_lnl.sh) so macOS System Settings unlocks Retina HiDPI tiles.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

OVR=/Library/Displays/Contents/Resources/Overrides
WS=/Library/Preferences/com.apple.windowserver
BK="/Users/yuanshuai/Desktop/intel-arc130v/backups/display-overrides"
MARK=IntelXeExternalHiDPI
MAXW=5120
MAXH=2880

ext_info() {
    # Extract DisplayVendorID, DisplayProductID, native W, native H, physical width mm, and EDID monitor name
    ioreg -lw0 -r -c IntelXeFramebufferPipe -d 4 2>/dev/null | python3 -c '
import re, sys
s = sys.stdin.read()
vid = re.search(r"\"DisplayVendorID\"\s*=\s*(\d+)", s)
pid = re.search(r"\"DisplayProductID\"\s*=\s*(\d+)", s)
tm = re.search(r"\"NVRMTiming\"\s*=\s*<([0-9a-fA-F]+)>", s)
w = h = 0
if tm and len(tm.group(1)) >= 64:
    b = bytes.fromhex(tm.group(1))
    w = int.from_bytes(b[8:12], "little")
    h = int.from_bytes(b[24:28], "little")
name = ""
phys_mm = 600
ed = re.search(r"\"IODisplayEDID\"\s*=\s*<([0-9a-fA-F]+)>", s)
if ed:
    eb = bytes.fromhex(ed.group(1))
    if len(eb) >= 23 and eb[21] > 0:
        phys_mm = eb[21] * 10
    for off in (54, 72, 90, 108):
        if off + 18 <= len(eb) and eb[off] == 0 and eb[off+1] == 0 and eb[off+3] == 0xFC:
            name = eb[off+5:off+18].split(b"\n")[0].decode("ascii", "ignore").strip()
            break
if vid and pid and w and h:
    nm = name if name else "External Display"
    print(f"{vid.group(1)} {pid.group(1)} {w} {h} {phys_mm} {nm}")
'
}

ovr_path() { printf '%s/DisplayVendorID-%x/DisplayProductID-%x' "$OVR" "$1" "$2"; }

entry() {
    local hex; hex=$(printf '%08x%08x' "$1" "$2"); shift 2
    for x in "$@"; do hex+=$(printf '%08x' "$x"); done
    printf '%s' "$hex" | xxd -r -p | base64
}

status() {
    local info vid="" pid="" w="" h="" pmm="" name="" f ovr=none ws fbp
    info=$(ext_info || true)
    if [ -n "$info" ]; then
        read -r vid pid w h pmm name <<<"$info"
        f=$(ovr_path "$vid" "$pid")
        if [ -f "$f" ]; then
            /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1 && ovr=ours || ovr=other
        fi
    fi
    ws=$(defaults read "$WS" DisplayResolutionEnabled 2>/dev/null || echo 0)
    fbp=$(ioreg -lw0 -r -c IntelXeFramebufferPipe -d 1 2>/dev/null | grep -c '"IOFBScalerInfo"' || true)
    echo "== External Display HiDPI Status (Pipe B) =="
    echo "  External monitor         ${name:-none detected}"
    echo "  Vendor:Product           ${vid:+$(printf '0x%04x:0x%04x' "$vid" "$pid")}"
    echo "  Native size              ${w:+${w}x${h} (${pmm} mm wide)}"
    echo "  Pipe B IOFBScalerInfo    $([ "$fbp" -gt 0 ] && echo yes || echo no)"
    echo "  DisplayResolutionEnabled $ws"
    echo "  Display override         $ovr ${f:+($f)}"
}

on() {
    [ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo $0 --on"; exit 1; }
    local info vid pid w h pmm name f tmp
    info=$(ext_info || true)
    [ -n "$info" ] || { echo "ERROR: No connected external display found under IntelXeFramebufferPipe"; exit 1; }
    read -r vid pid w h pmm name <<<"$info"
    f=$(ovr_path "$vid" "$pid")
    mkdir -p "$BK"
    if [ -f "$f" ] && ! /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1; then
        local bak="$BK/DisplayVendorID-$(printf '%x' "$vid")-ProductID-$(printf '%x' "$pid")-$(date +%Y%m%d-%H%M%S).bak"
        cp -p "$f" "$bak"
        echo "  Backed up existing override -> $bak"
    fi
    local looks=() def_lw=1920
    if [ $((w * 9)) -eq $((h * 16)) ]; then
        # 16:9 external monitors (2560x1440 QHD or 3840x2160 4K)
        for pair in "2560 1440" "2048 1152" "1920 1080" "1600 900" "1440 810" "1280 720"; do
            read -r lw lh <<<"$pair"
            if [ $((2 * lw)) -le $MAXW ] && [ $((2 * lh)) -le $MAXH ] && [ "$lw" -lt "$w" ]; then
                looks+=("$lw $lh")
            fi
        done
        [ "$w" -ge 3840 ] && def_lw=1920 || def_lw=1920
    elif [ $((w * 10)) -eq $((h * 16)) ]; then
        for pair in "2048 1280" "1920 1200" "1680 1050" "1440 900" "1280 800"; do
            read -r lw lh <<<"$pair"
            if [ $((2 * lw)) -le $MAXW ] && [ $((2 * lh)) -le $MAXH ] && [ "$lw" -lt "$w" ]; then
                looks+=("$lw $lh")
            fi
        done
        def_lw=1680
    else
        for fx in 4/5 3/4 2/3 5/8 1/2; do
            local lw=$(( (w * ${fx%/*} / ${fx#*/}) & ~1 )) lh=$(( (h * ${fx%/*} / ${fx#*/}) & ~1 ))
            if [ $((2 * lw)) -le $MAXW ] && [ $((2 * lh)) -le $MAXH ]; then looks+=("$lw $lh"); fi
        done
        def_lw=$(( (w * 3 / 4) & ~1 ))
    fi
    local ppmm
    ppmm=$(python3 -c "print(f'{(2.0 * $def_lw) / max(100, $pmm):.7f}')")
    tmp=$(mktemp -t hidpi_ext)
    plutil -create xml1 "$tmp"
    plutil -insert DisplayProductName -string "$name" "$tmp"
    plutil -insert DisplayVendorID -integer "$vid" "$tmp"
    plutil -insert DisplayProductID -integer "$pid" "$tmp"
    plutil -insert "$MARK" -bool YES "$tmp"
    plutil -insert target-default-ppmm -float "$ppmm" "$tmp"
    # Patch IODisplayEDID when the monitor's CTA-861 HDMI/YCbCr extension triggers macOS IOFBtv=True
    # (kDisplayModeTelevisionFlag 0x00100000), which causes CoreDisplay to strip all 2x Retina HiDPI modes.
    local edid_b64
    edid_b64=$(ioreg -lw0 -r -c IntelXeFramebufferPipe -d 4 2>/dev/null | python3 -c '
import base64, re, struct, sys
s = sys.stdin.read()
ed = re.search(r"\"IODisplayEDID\"\s*=\s*<([0-9a-fA-F]+)>", s)
tr = re.search(r"\"IOFBTimingRange\"\s*=\s*<([0-9a-fA-F]+)>", s)
if not ed:
    sys.exit(0)
eb = bytes.fromhex(ed.group(1))
if len(eb) < 256 or eb[126] < 1 or eb[128] != 0x02:
    sys.exit(0)
# Check if CTA extension has YCbCr/underscan/audio/HDMI flags that cause IOFBtv=True
cta = eb[128:256]
if (cta[3] & 0xF0) == 0 and b"\x03\x0c\x00" not in cta[4:max(4, min(127, cta[2]))]:
    sys.exit(0)
max_pclk_khz = 540000
if tr:
    tb = bytes.fromhex(tr.group(1))
    if len(tb) >= 48:
        max_pclk_hz = struct.unpack("<Q", tb[40:48])[0]
        if max_pclk_hz >= 100000000:
            max_pclk_khz = max_pclk_hz // 1000
base = bytearray(eb[:128])
base[24] &= ~0x18   # force RGB 4:4:4 only (no YCbCr)
# Find base DTD0 native size & clock
p0 = base[54] | (base[55] << 8)
w0 = base[56] | ((base[58] & 0xF0) << 4)
h0 = base[59] | ((base[61] & 0xF0) << 4)
best_dtd = None
best_pclk = p0 * 10
pos = cta[2]
while pos >= 4 and pos + 18 <= 127:
    d = cta[pos:pos+18]
    p = d[0] | (d[1] << 8)
    if p == 0:
        break
    ha = d[2] | ((d[4] & 0xF0) << 4)
    va = d[5] | ((d[7] & 0xF0) << 4)
    if ha == w0 and va == h0 and best_pclk < p * 10 <= max_pclk_khz:
        best_pclk = p * 10
        best_dtd = d
    pos += 18
if best_dtd is not None:
    # Prefer replacing a dummy (0x10) or serial (0xFF) descriptor; preserve name (0xFC) & range (0xFD)
    slot = None
    for tag in (0x10, 0xFF, 0xFE):
        for off in (72, 90, 108):
            if base[off] == 0 and base[off+1] == 0 and base[off+3] == tag:
                slot = off
                break
        if slot is not None:
            break
    if slot is not None:
        base[slot:slot+18] = best_dtd
base[126] = 0   # strip CTA-861 TV extension block
base[127] = (256 - (sum(base[:127]) & 0xFF)) & 0xFF
assert (sum(base) & 0xFF) == 0
print(base64.b64encode(bytes(base)).decode("ascii"))
' || true)
    if [ -n "$edid_b64" ]; then
        plutil -insert IODisplayEDID -data "$edid_b64" "$tmp"
        echo "  OK  Patched IODisplayEDID (stripped CTA-861 HDMI-TV/YCbCr flags -> RGB-only, keeping high-Hz DTD)"
    fi
    plutil -insert scale-resolutions -array "$tmp"
    local n=0 l lw lh
    # Exact 4 Apple Retina HiDPI entry formats (matching hidpi_lnl.sh, including 0x00200000 HiDPI flag)
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)))" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 1 $((0x00200000)))" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 1)" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 9 $((0x00A00000)))" "$tmp"; n=$((n+1)); done
    plutil -lint "$tmp" >/dev/null
    mkdir -p "$(dirname "$f")"
    install -o root -g wheel -m 644 "$tmp" "$f"; rm -f "$tmp"
    defaults write "$WS" DisplayResolutionEnabled -bool YES
    echo "  OK  Installed $f ($name, ${w}x${h}, target-default-ppmm=$ppmm)"
    echo "  OK  Retina HiDPI tiles: $(printf '%s ' "${looks[@]/ /x}")"
    echo "Reboot to apply."
}

off() {
    [ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo $0 --off"; exit 1; }
    local info vid pid w h pmm name f
    info=$(ext_info || true)
    [ -n "$info" ] || { echo "ERROR: No connected external display found under IntelXeFramebufferPipe"; exit 1; }
    read -r vid pid w h pmm name <<<"$info"
    f=$(ovr_path "$vid" "$pid")
    if [ -f "$f" ] && /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1; then
        rm -f "$f"
        echo "  OK  Removed $f"
    else
        echo "  No $MARK override found at $f"
    fi
}

case "${1:---status}" in
    --status) status ;;
    --on)     on ;;
    --off)    off ;;
    *) echo "Usage: $0 [--status|--on|--off]"; exit 1 ;;
esac
