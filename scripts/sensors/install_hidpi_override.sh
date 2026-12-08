#!/usr/bin/env bash
set -euo pipefail

SRC="/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/out/DisplayProductID-1428"
DST="/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428"
BAK="/Users/yuanshuai/Desktop/others/backups/DisplayProductID-1428.bak"

plutil -lint "${SRC}"
if [[ ! -f "${BAK}" ]]; then
  cp "${DST}" "${BAK}"
fi
sudo cp "${SRC}" "${DST}"
sudo chown root:wheel "${DST}"
sudo chmod 644 "${DST}"
plutil -lint "${DST}"
echo "Installed portrait 2x HiDPI override -> ${DST}"
echo "Backup preserved at ${BAK}"
