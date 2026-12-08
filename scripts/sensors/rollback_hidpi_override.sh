#!/usr/bin/env bash
set -euo pipefail

DST="/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-1428"
BAK="/Users/yuanshuai/Desktop/others/backups/DisplayProductID-1428.bak"

sudo cp "${BAK}" "${DST}"
sudo chown root:wheel "${DST}"
sudo chmod 644 "${DST}"
plutil -lint "${DST}"
echo "Restored original DisplayProductID-1428 from ${BAK}"
