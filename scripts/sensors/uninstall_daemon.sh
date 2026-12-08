#!/usr/bin/env bash
set -euo pipefail

LABEL="io.github.megabook.lnl-sensor-daemon"
PLIST="${HOME}/Library/LaunchAgents/${LABEL}.plist"
UID_NUM="$(id -u)"

launchctl bootout "gui/${UID_NUM}/${LABEL}" 2>/dev/null || true
rm -f "${PLIST}"
echo "Uninstalled ${LABEL}"
