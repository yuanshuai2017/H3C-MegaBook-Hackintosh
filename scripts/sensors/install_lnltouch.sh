#!/usr/bin/env bash
set -euo pipefail

KEXT_SRC="/Users/yuanshuai/Desktop/others/LnlI2CTouch/out/LnlI2CTouch.kext"
OC_DIR="/Volumes/OC/EFI/OC"
KEXT_DST="${OC_DIR}/Kexts/LnlI2CTouch.kext"
CFG="${OC_DIR}/config.plist"
BAK_DIR="/Users/yuanshuai/Desktop/others/backups"
PRISTINE_BAK="${BAK_DIR}/config.plist.bak.pre_lnltouch"

if [[ ! -d "${KEXT_SRC}" ]]; then
  echo "ERROR: ${KEXT_SRC} not found. Run build.py first." >&2
  exit 1
fi
if [[ ! -f "${CFG}" ]]; then
  echo "ERROR: ${CFG} not found. Is OC EFI mounted at /Volumes/OC?" >&2
  exit 1
fi

mkdir -p "${BAK_DIR}"
if [[ ! -f "${PRISTINE_BAK}" ]]; then
  cp "${CFG}" "${PRISTINE_BAK}"
  echo "Saved pristine backup: ${PRISTINE_BAK}"
fi
STAMP_BAK="${BAK_DIR}/config.plist.bak.$(date +%Y%m%d-%H%M%S)"
cp "${CFG}" "${STAMP_BAK}"
echo "Saved timestamped backup: ${STAMP_BAK}"

rm -rf "${KEXT_DST}"
cp -R "${KEXT_SRC}" "${KEXT_DST}"
echo "Installed kext: ${KEXT_DST}"
shasum -a 256 "${KEXT_DST}/Contents/MacOS/LnlI2CTouch"

python3 - "${CFG}" <<'PY'
import plistlib, sys
cfg_path = sys.argv[1]
with open(cfg_path, "rb") as f:
    cfg = plistlib.load(f)

entry = {
    "Arch": "x86_64",
    "BundlePath": "LnlI2CTouch.kext",
    "Comment": "Lunar Lake I2C4 (8086:a850) Goodix GXTP7386 HID-over-I2C touchscreen",
    "Enabled": True,
    "ExecutablePath": "Contents/MacOS/LnlI2CTouch",
    "MaxKernel": "",
    "MinKernel": "",
    "PlistPath": "Contents/Info.plist",
}

adds = cfg["Kernel"]["Add"]
idx = next((i for i, k in enumerate(adds) if k.get("BundlePath") == "LnlI2CTouch.kext"), None)
if idx is not None:
    adds[idx] = entry
    print(f"Updated existing Kernel->Add[{idx}] entry for LnlI2CTouch.kext")
else:
    adds.append(entry)
    print(f"Appended Kernel->Add[{len(adds)-1}] entry for LnlI2CTouch.kext")

with open(cfg_path, "wb") as f:
    plistlib.dump(cfg, f)
PY

plutil -lint "${CFG}"
echo "Verified ${CFG} with plutil -lint: OK"
echo "Note: emergency disable boot-arg is -lnltouch_off; rollback script is rollback_lnltouch.sh."
