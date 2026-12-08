#!/usr/bin/env bash
set -euo pipefail

LABEL="io.github.megabook.lnl-sensor-daemon"
PLIST="${HOME}/Library/LaunchAgents/${LABEL}.plist"
DAEMON="/Users/yuanshuai/Desktop/others/LnlI2CSensors/out/lnl-sensor-daemon"
ROTATE="/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/out/rotate_display"
LOG="/tmp/lnl-sensor-daemon.log"

if [[ ! -x "${DAEMON}" ]]; then
  echo "ERROR: ${DAEMON} not found or not executable" >&2
  exit 1
fi
if [[ ! -x "${ROTATE}" ]]; then
  echo "ERROR: ${ROTATE} not found or not executable" >&2
  exit 1
fi

mkdir -p "${HOME}/Library/LaunchAgents"

cat > "${PLIST}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${LABEL}</string>
  <key>ProgramArguments</key>
  <array>
    <string>${DAEMON}</string>
    <string>--rotate-bin</string>
    <string>${ROTATE}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <true/>
  <key>ProcessType</key>
  <string>Interactive</string>
  <key>StandardOutPath</key>
  <string>${LOG}</string>
  <key>StandardErrorPath</key>
  <string>${LOG}</string>
</dict>
</plist>
EOF

plutil -lint "${PLIST}"

UID_NUM="$(id -u)"
launchctl bootout "gui/${UID_NUM}/${LABEL}" 2>/dev/null || true
launchctl bootstrap "gui/${UID_NUM}" "${PLIST}"
launchctl kickstart -k "gui/${UID_NUM}/${LABEL}"

echo "Installed and started ${LABEL}"
echo "Log: ${LOG}"
sleep 0.5
tail -n 10 "${LOG}" 2>/dev/null || true
