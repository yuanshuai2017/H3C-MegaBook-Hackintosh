#!/bin/bash
# HiDPI setup for Lunar Lake (Arc 130V) Built-in 16:10 panel (2880x1800 @ 120/60 Hz)
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH
OVR=/Library/Displays/Contents/Resources/Overrides
WS=/Library/Preferences/com.apple.windowserver
BK="/Library/Application Support/intel-gpu-macos-driver"
MARK=IntelXeHiDPI
MAXW=4096
MAXH=2400

display_ids() {
    ioreg -lw0 -r -c IODisplayConnect 2>/dev/null | awk -F' = ' '/"DisplayVendorID"/{v=$2} /"DisplayProductID"/{p=$2} END{if (v != "" && p != "") print v, p}'
}
native_size() {
    ioreg -lw0 -r -c IntelXeFramebuffer 2>/dev/null | sed -n 's/.*"IntelXeFBModes" = "\([0-9]*x[0-9]*\).*/\1/p' | head -1
}
ovr_path() { printf '%s/DisplayVendorID-%x/DisplayProductID-%x' "$OVR" "$1" "$2"; }

entry() {
    local hex; hex=$(printf '%08x%08x' "$1" "$2"); shift 2
    for x in "$@"; do hex+=$(printf '%08x' "$x"); done
    printf '%s' "$hex" | xxd -r -p | base64
}

status() {
    local ids vid="" pid="" f ovr=none nv ws fbp edid
    ids=$(display_ids)
    [ -n "$ids" ] && read -r vid pid <<<"$ids"
    nv=$(nvram intelxefb-hidpi 2>/dev/null | cut -f2 || true); [ "$nv" = 1 ] || nv=0
    ws=$(defaults read "$WS" DisplayResolutionEnabled 2>/dev/null || echo 0)
    fbp=$(ioreg -lw0 -r -c IntelXeFramebuffer 2>/dev/null | grep -c '"IOFBScalerInfo"' || true)
    edid=$(ioreg -lw0 -r -c IntelXeFramebuffer 2>/dev/null | sed -n 's/.*"IntelXeFBEdidAux" = "\(.*\)"/\1/p' | head -1)
    if [ -n "$vid" ]; then
        f=$(ovr_path "$vid" "$pid")
        if [ -f "$f" ]; then
            /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1 && ovr=ours || ovr=other
        fi
    fi
    echo "== HiDPI Status (Arc 130V / LNL) =="
    echo "  EDID AUX channel         ${edid:-none}"
    echo "  Display Vendor:Product   ${vid:+$(printf '0x%04x:0x%04x' "$vid" "$pid")}"
    echo "  Native panel size        $(native_size)"
    echo "  IOFBScalerInfo active    $([ "$fbp" -gt 0 ] && echo yes || echo no)"
    echo "  NVRAM intelxefb-hidpi    $nv"
    echo "  DisplayResolutionEnabled $ws"
    echo "  Display override         $ovr"
}

on() {
    [ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo sh $0 --on"; exit 1; }
    local ids vid pid size w h f tmp
    ids=$(display_ids)
    [ -n "$ids" ] || { echo "ERROR: No DisplayVendorID/DisplayProductID found"; exit 1; }
    read -r vid pid <<<"$ids"
    size=$(native_size); [ -n "$size" ] || { echo "ERROR: IntelXeFBModes not found"; exit 1; }
    w=${size%x*} h=${size#*x}
    f=$(ovr_path "$vid" "$pid")
    if [ -f "$f" ] && ! /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1; then
        cp "$f" "$f.bak"
    fi
    local looks=()
    if [ $((w * 10)) -eq $((h * 16)) ]; then
        for pair in "1920 1200" "1800 1124" "1680 1050" "1440 900" "1280 800"; do
            read -r lw lh <<<"$pair"
            if [ $((2 * lw)) -le $MAXW ] && [ $((2 * lh)) -le $MAXH ] && [ "$lw" -lt "$w" ]; then
                looks+=("$lw $lh")
            fi
        done
    else
        for fx in 4/5 3/4 2/3 5/8 1/2; do
            local lw=$(( (w * ${fx%/*} / ${fx#*/}) & ~1 )) lh=$(( (h * ${fx%/*} / ${fx#*/}) & ~1 ))
            if [ $((2 * lw)) -le $MAXW ] && [ $((2 * lh)) -le $MAXH ]; then looks+=("$lw $lh"); fi
        done
    fi
    tmp=$(mktemp -t hidpi)
    plutil -create xml1 "$tmp"
    plutil -insert DisplayProductName -string "Color LCD" "$tmp"
    plutil -insert DisplayVendorID -integer "$vid" "$tmp"
    plutil -insert DisplayProductID -integer "$pid" "$tmp"
    plutil -insert "$MARK" -bool YES "$tmp"
    plutil -insert target-default-ppmm -float 10.0699301 "$tmp"
    plutil -insert scale-resolutions -array "$tmp"
    local n=0 l lw lh
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)))" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 1 $((0x00200000)))" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 1)" "$tmp"; n=$((n+1)); done
    for l in "${looks[@]}"; do read -r lw lh <<<"$l"; plutil -insert "scale-resolutions.$n" -data "$(entry $((2*lw)) $((2*lh)) 9 $((0x00A00000)))" "$tmp"; n=$((n+1)); done
    plutil -lint "$tmp" >/dev/null
    mkdir -p "$(dirname "$f")" "$BK"
    install -o root -g wheel -m 644 "$tmp" "$f"; rm -f "$tmp"
    defaults write "$WS" DisplayResolutionEnabled -bool YES
    nvram intelxefb-hidpi=1
    echo "  OK  Installed $f (DisplayProductName=Color LCD)"
    echo "  OK  HiDPI sizes: $(printf '%s ' "${looks[@]/ /x}")"
    echo "  OK  DisplayResolutionEnabled=YES, NVRAM intelxefb-hidpi=1"
    echo "Please reboot now!"
}

off() {
    [ "$(id -u)" = 0 ] || { echo "Please run with sudo: sudo sh $0 --off"; exit 1; }
    local ids vid pid f
    ids=$(display_ids)
    if [ -n "$ids" ]; then
        read -r vid pid <<<"$ids"; f=$(ovr_path "$vid" "$pid")
        if [ -f "$f" ] && /usr/libexec/PlistBuddy -c "Print :$MARK" "$f" >/dev/null 2>&1; then rm -f "$f"; echo "  OK  Removed $f"; fi
    fi
    nvram intelxefb-hidpi=0
    echo "  OK  NVRAM intelxefb-hidpi=0 (reboot to apply)"
}

case "${1:-}" in
    "") status ;;
    --on) on ;;
    --off) off ;;
    *) echo "Usage: sh $0 [--on|--off]"; exit 2 ;;
esac
