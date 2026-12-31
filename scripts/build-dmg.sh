#!/usr/bin/env bash
# Build the native Swift Axlion Self-Host app and package it as a universal .dmg.
# Runs on macOS only (a GitHub Actions macos runner counts). Unsigned / ad-hoc
# signed: no Apple Developer account, no notarization — Gatekeeper will ask
# for right-click -> Open on first launch.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="${AXLION_VERSION:-0.2.0}"
APP_NAME="Axlion"
DIST="$ROOT/dist"
STAGE="$DIST/dmg-stage"
APP="$STAGE/$APP_NAME.app"
DMG="$DIST/Axlion-Self-Host-$VERSION.dmg"

if [[ "$(uname)" != "Darwin" ]]; then
  echo "error: building a .dmg needs macOS (hdiutil + SwiftUI). Run this on a Mac or GitHub Actions." >&2
  exit 1
fi

cd "$ROOT/swift"
echo "==> swift build (universal: arm64 + x86_64)"
swift build -c release --arch arm64 --arch x86_64

BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/$APP_NAME"
if [[ ! -x "$BIN" ]]; then
  echo "error: built binary not found at $BIN" >&2
  exit 1
fi
echo "==> binary: $BIN"
file "$BIN" || true
lipo -archs "$BIN" || true

echo "==> assembling $APP_NAME.app"
rm -rf "$STAGE"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$APP_NAME"
cp "$ROOT/swift/Packaging/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
ln -s /Applications "$STAGE/Applications"

echo "==> ad-hoc codesign (unsigned build, no Apple Developer account)"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "==> creating $DMG"
mkdir -p "$DIST"
rm -f "$DMG"
hdiutil create \
  -volname "Axlion Self-Host" \
  -srcfolder "$STAGE" \
  -ov -format UDZO \
  "$DMG"

echo "==> verifying DMG"
hdiutil verify "$DMG"
ls -lh "$DMG"
shasum -a 256 "$DMG"
echo "done: $DMG"
