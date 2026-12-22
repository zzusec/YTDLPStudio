#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="$(tr -d '[:space:]' < "$ROOT/VERSION")"
ICON_PATH="$ROOT/macos/Assets/AppIcon.icns"

if [ ! -f "$ICON_PATH" ]; then
    swift "$ROOT/scripts/generate-icon.swift" "$ICON_PATH"
fi

ARCHS=("arm64" "x86_64")
SWIFT_ARCH_ARGS=()
for arch in "${ARCHS[@]}"; do
    SWIFT_ARCH_ARGS+=("--arch" "$arch")
done

swift build -c release "${SWIFT_ARCH_ARGS[@]}"
BIN_PATH="$(swift build -c release "${SWIFT_ARCH_ARGS[@]}" --show-bin-path)/iReel"

APP_DIR="$ROOT/dist/iReel.app"
rm -rf "$APP_DIR" "$ROOT/dist/YTDLPStudio.app"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/iReel"
strip -x "$APP_DIR/Contents/MacOS/iReel"
cp "$ICON_PATH" "$APP_DIR/Contents/Resources/AppIcon.icns"
cp -R "$ROOT/Resources/yt_dlp_plugins" "$APP_DIR/Contents/Resources/yt_dlp_plugins"
cp "$ROOT/macos/Info.plist" "$APP_DIR/Contents/Info.plist"

plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP_DIR/Contents/Info.plist"

find "$APP_DIR" -name ".DS_Store" -delete
find "$APP_DIR" -name "._*" -delete
find "$APP_DIR" -name "__pycache__" -type d -prune -exec rm -rf {} +
xattr -cr "$APP_DIR"

for arch in "${ARCHS[@]}"; do
    lipo "$APP_DIR/Contents/MacOS/iReel" -verify_arch "$arch"
done

codesign --force --deep --sign - "$APP_DIR"
printf '%s\n' "$APP_DIR"
