#!/usr/bin/env bash
set -euo pipefail

ROOT="/Users/yuanshuai/Desktop/others/LnlI2CSensors"
ROTATE_BIN="/Users/yuanshuai/Desktop/others/IntelXeFB-rotate/out/rotate_display"
SRC="${ROOT}/app/MegaBookSensors.m"
OUT_APP="${ROOT}/out/MegaBookSensors.app"
INSTALL_APP="/Applications/MegaBookSensors.app"

if [[ ! -x "${ROTATE_BIN}" ]]; then
  echo "ERROR: ${ROTATE_BIN} not found" >&2
  exit 1
fi

rm -rf "${OUT_APP}"
mkdir -p "${OUT_APP}/Contents/MacOS" "${OUT_APP}/Contents/Resources"

clang -O2 -Wall -Wextra -fobjc-arc \
  -framework Cocoa -framework CoreGraphics -lm \
  "${SRC}" -o "${OUT_APP}/Contents/MacOS/MegaBookSensors"

cp "${ROTATE_BIN}" "${OUT_APP}/Contents/MacOS/rotate_display"
chmod +x "${OUT_APP}/Contents/MacOS/MegaBookSensors" "${OUT_APP}/Contents/MacOS/rotate_display"
if [[ -f "${ROOT}/app/AppIcon.icns" ]]; then
  cp "${ROOT}/app/AppIcon.icns" "${OUT_APP}/Contents/Resources/AppIcon.icns"
fi

cat > "${OUT_APP}/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>zh_CN</string>
  <key>CFBundleExecutable</key>
  <string>MegaBookSensors</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.megabook.sensors</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>MegaBookSensors</string>
  <key>CFBundleDisplayName</key>
  <string>MegaBook Sensors</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

plutil -lint "${OUT_APP}/Contents/Info.plist"
codesign --force --deep --sign - "${OUT_APP}"

# Stop any legacy CLI daemon or old menu bar instance before installing
UID_NUM="$(id -u)"
launchctl bootout "gui/${UID_NUM}/io.github.megabook.lnl-sensor-daemon" 2>/dev/null || true
rm -f "${HOME}/Library/LaunchAgents/io.github.megabook.lnl-sensor-daemon.plist"
pkill -x lnl-sensor-daemon 2>/dev/null || true
pkill -x MegaBookSensors 2>/dev/null || true
sleep 0.3

# Install to /Applications and launch!
rm -rf "${INSTALL_APP}"
cp -R "${OUT_APP}" "${INSTALL_APP}"
touch "${INSTALL_APP}"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "${INSTALL_APP}" >/dev/null 2>&1 || true
open "${INSTALL_APP}"

echo "Built & launched: ${INSTALL_APP}"
