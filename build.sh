#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/shelf-build.XXXXXX")"
APP="$STAGING_DIR/Shelf.app"
SDK="$(xcrun --show-sdk-path --sdk macosx)"

rm -rf "$ROOT/build"
mkdir -p "$ROOT/build" "$APP/Contents/MacOS" "$APP/Contents/Resources"

cleanup() {
  rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

swiftc -o "$APP/Contents/MacOS/Shelf" \
  "$ROOT/Shelf/"*.swift \
  -sdk "$SDK" \
  -target arm64-apple-macos13.0 \
  -framework AppKit \
  -framework QuickLookThumbnailing \
  -framework Carbon \
  -framework QuartzCore

cp "$ROOT/Shelf/Info.resolved.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Shelf.icns" "$APP/Contents/Resources/Shelf.icns"
codesign --force --deep --sign - "$APP"

swiftc -o "$ROOT/build/shelfctl" "$ROOT/shelfctl.swift" "$ROOT/Shelf/Automation.swift" "$ROOT/Shelf/ShelfSettings.swift"
swiftc -o "$ROOT/build/windowcount" "$ROOT/windowcount.swift"

INSTALL_DEST="/Applications/Shelf.app"
rm -rf "$INSTALL_DEST"
ditto "$APP" "$INSTALL_DEST"
codesign --force --deep --sign - "$INSTALL_DEST"

echo "Installed $INSTALL_DEST"