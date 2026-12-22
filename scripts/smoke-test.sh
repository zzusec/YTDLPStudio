#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "[smoke] 1/4 Generating icon & building YTDLPStudio.app..."
APP_PATH="$(bash "$ROOT/scripts/build-app.sh" | tail -n 1)"

echo "[smoke] 2/4 Verifying bundle structure, universal binary & signature..."
test -f "$APP_PATH/Contents/MacOS/YTDLPStudio"
test -f "$APP_PATH/Contents/Resources/AppIcon.icns"
test -f "$APP_PATH/Contents/Resources/yt_dlp_plugins/douyin-nowm/yt_dlp_plugins/extractor/douyin_enhanced.py"
lipo "$APP_PATH/Contents/MacOS/YTDLPStudio" -verify_arch arm64
lipo "$APP_PATH/Contents/MacOS/YTDLPStudio" -verify_arch x86_64
codesign --verify --deep --strict "$APP_PATH"

echo "[smoke] 3/4 Compiling bundled yt-dlp Python plugin..."
python3 -m py_compile "$APP_PATH/Contents/Resources/yt_dlp_plugins/douyin-nowm/yt_dlp_plugins/extractor/douyin_enhanced.py"
find "$APP_PATH" -name "__pycache__" -type d -prune -exec rm -rf {} +
codesign --force --deep --sign - "$APP_PATH"

echo "[smoke] 4/4 Running binary --self-check..."
SELF_CHECK_JSON="$("$APP_PATH/Contents/MacOS/YTDLPStudio" --self-check)"
echo "$SELF_CHECK_JSON"
echo "$SELF_CHECK_JSON" | grep -q '"ready" : true'
echo "$SELF_CHECK_JSON" | grep -q '"douyinPluginReady" : true'

echo "[smoke] PASS"
