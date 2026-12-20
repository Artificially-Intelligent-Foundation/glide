#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_NAME="Glide"
BUNDLE_ID="com.glide.app"
VERSION="0.1.0"
BUILD_NUMBER="1"
CONFIG="${CONFIG:-release}"
ARCHS="${ARCHS:-arm64 x86_64}"
IDENTITY="${IDENTITY:--}"

APP_DIR="build/${APP_NAME}.app"
CONTENTS="${APP_DIR}/Contents"

echo "==> compiling ($CONFIG, ${ARCHS})"
# shellcheck disable=SC2086
swift build -c "$CONFIG" $(for a in $ARCHS; do printf -- "--arch %s " "$a"; done)

BIN_DIR=".build/apple/Products/$(echo "$CONFIG" | awk '{print toupper(substr($0,1,1)) substr($0,2)}')"
if [ ! -f "${BIN_DIR}/${APP_NAME}" ]; then
  BIN_DIR=".build/${CONFIG}"
fi

echo "==> assembling bundle"
rm -rf "$APP_DIR"
mkdir -p "${CONTENTS}/MacOS" "${CONTENTS}/Resources"

cp "${BIN_DIR}/${APP_NAME}" "${CONTENTS}/MacOS/${APP_NAME}"

# SPM resource bundles (fonts) must sit next to the executable's Resources.
for bundle in "${BIN_DIR}"/*.bundle; do
  [ -e "$bundle" ] || continue
  cp -R "$bundle" "${CONTENTS}/Resources/"
done

if [ -f Resources/AppIcon.icns ]; then
  cp Resources/AppIcon.icns "${CONTENTS}/Resources/AppIcon.icns"
fi

if [ -d Resources/IconDetect.mlpackage ]; then
  rm -rf "${CONTENTS}/Resources/IconDetect.mlpackage"
  cp -R Resources/IconDetect.mlpackage "${CONTENTS}/Resources/IconDetect.mlpackage"
fi

cat > "${CONTENTS}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>CFBundleExecutable</key><string>${APP_NAME}</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleName</key><string>${APP_NAME}</string>
  <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSUIElement</key><false/>
  <key>NSMicrophoneUsageDescription</key><string>Glide listens so you can talk to it.</string>
  <key>NSHumanReadableCopyright</key><string>MITNC-1.0</string>
</dict>
</plist>
PLIST

echo "==> signing (identity: ${IDENTITY})"
codesign --force --deep --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$APP_DIR"

echo "==> done: ${APP_DIR}"
