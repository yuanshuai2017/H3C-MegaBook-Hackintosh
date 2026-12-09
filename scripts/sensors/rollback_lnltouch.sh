#!/usr/bin/env bash
set -euo pipefail

OC_DIR="/Volumes/OC/EFI/OC"
KEXT_DST="${OC_DIR}/Kexts/LnlI2CTouch.kext"
CFG="${OC_DIR}/config.plist"
PRISTINE_BAK="/Users/yuanshuai/Desktop/others/backups/config.plist.bak.pre_lnltouch"

rm -rf "${KEXT_DST}"
if [[ -f "${PRISTINE_BAK}" ]]; then
  cp "${PRISTINE_BAK}" "${CFG}"
  plutil -lint "${CFG}"
  echo "Rolled back ${CFG} from ${PRISTINE_BAK} and removed ${KEXT_DST}"
else
  echo "Removed ${KEXT_DST} (no pristine backup found at ${PRISTINE_BAK})"
fi
