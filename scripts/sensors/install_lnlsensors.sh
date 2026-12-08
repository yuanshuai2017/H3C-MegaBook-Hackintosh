#!/usr/bin/env bash
set -euo pipefail

KEXT_SRC="/Users/yuanshuai/Desktop/others/LnlI2CSensors/out/LnlI2CSensors.kext"
OC_DIR="/Volumes/OC/EFI/OC"
CFG="${OC_DIR}/config.plist"
KEXT_DST="${OC_DIR}/Kexts/LnlI2CSensors.kext"
BAK_DIR="/Users/yuanshuai/Desktop/others/backups"
ORIG_BAK="${BAK_DIR}/config.plist.bak.pre_lnlsensors"
TS_BAK="${BAK_DIR}/config.plist.bak.$(date +%Y%m%d-%H%M%S)"

if [ ! -d "${KEXT_SRC}" ]; then
    echo "ERROR: ${KEXT_SRC} not found. Run build.py first." >&2
    exit 1
fi
if [ ! -f "${CFG}" ]; then
    echo "ERROR: ${CFG} not found. Mount the OC EFI volume at /Volumes/OC first." >&2
    exit 1
fi

mkdir -p "${BAK_DIR}"
if [ ! -f "${ORIG_BAK}" ]; then
    cp -p "${CFG}" "${ORIG_BAK}"
    echo "Saved pristine backup: ${ORIG_BAK}"
fi
cp -p "${CFG}" "${TS_BAK}"
echo "Saved timestamped backup: ${TS_BAK}"

# Copy kext cleanly into EFI/OC/Kexts (no .bak files inside Kexts/)
rm -rf "${KEXT_DST}"
cp -R "${KEXT_SRC}" "${KEXT_DST}"
echo "Installed kext: ${KEXT_DST}"
shasum -a 256 "${KEXT_DST}/Contents/MacOS/LnlI2CSensors"

# Safely add or update LnlI2CSensors.kext in config.plist Kernel -> Add
python3 - "${CFG}" <<'PY'
import plistlib, sys

cfg_path = sys.argv[1]
with open(cfg_path, "rb") as f:
    cfg = plistlib.load(f)

entry = {
    "Arch": "x86_64",
    "BundlePath": "LnlI2CSensors.kext",
    "Comment": "Lunar Lake I2C2 (8086:a87a) BOSC0200 accel + CPLM3218 ALS",
    "Enabled": True,
    "ExecutablePath": "Contents/MacOS/LnlI2CSensors",
    "MaxKernel": "",
    "MinKernel": "",
    "PlistPath": "Contents/Info.plist",
}

adds = cfg["Kernel"]["Add"]
for i, item in enumerate(adds):
    if item.get("BundlePath") == "LnlI2CSensors.kext":
        adds[i] = entry
        print(f"Updated existing Kernel->Add[{i}] entry for LnlI2CSensors.kext")
        break
else:
    adds.append(entry)
    print(f"Appended Kernel->Add[{len(adds)-1}] entry for LnlI2CSensors.kext")

with open(cfg_path, "wb") as f:
    plistlib.dump(cfg, f, sort_keys=False)
PY

if ! plutil -lint "${CFG}"; then
    echo "ERROR: plutil -lint failed! Restoring ${TS_BAK}..." >&2
    cp -p "${TS_BAK}" "${CFG}"
    rm -rf "${KEXT_DST}"
    exit 1
fi

echo "Verified ${CFG} with plutil -lint: OK"
echo "Note: emergency disable boot-arg is -lnlsensors_off; rollback script is rollback_lnlsensors.sh."
