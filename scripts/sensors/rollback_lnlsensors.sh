#!/usr/bin/env bash
set -euo pipefail

OC_DIR="/Volumes/OC/EFI/OC"
CFG="${OC_DIR}/config.plist"
KEXT_DST="${OC_DIR}/Kexts/LnlI2CSensors.kext"
ORIG_BAK="/Users/yuanshuai/Desktop/others/backups/config.plist.bak.pre_lnlsensors"

if [ ! -f "${ORIG_BAK}" ]; then
    echo "ERROR: backup ${ORIG_BAK} not found." >&2
    exit 1
fi
if [ ! -d "${OC_DIR}" ]; then
    echo "ERROR: ${OC_DIR} not found. Mount OC EFI at /Volumes/OC first." >&2
    exit 1
fi

cp -p "${ORIG_BAK}" "${CFG}"
rm -rf "${KEXT_DST}"
plutil -lint "${CFG}"
echo "Rolled back ${CFG} from ${ORIG_BAK} and removed ${KEXT_DST}."
