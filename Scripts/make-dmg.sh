#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP="build/Glide.app"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")"
OUT="build/Glide-${VERSION}.dmg"

echo "==> background"
swiftc -O Scripts/make-dmg-background.swift -o build/make-dmg-background
build/make-dmg-background build/dmg-background.png

echo "==> staging"
rm -rf build/dmg-src
mkdir -p build/dmg-src
cp -R "$APP" build/dmg-src/

echo "==> dmg"
rm -f "$OUT"
create-dmg \
  --volname "Glide" \
  --volicon Resources/AppIcon.icns \
  --background build/dmg-background.png \
  --window-pos 200 120 \
  --window-size 660 420 \
  --icon-size 110 \
  --icon "Glide.app" 165 210 \
  --hide-extension "Glide.app" \
  --app-drop-link 495 210 \
  --no-internet-enable \
  "$OUT" build/dmg-src

echo "==> $OUT"
