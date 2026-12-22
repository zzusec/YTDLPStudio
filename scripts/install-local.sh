#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILT_APP=""
OPEN_AFTER=0

while [ $# -gt 0 ]; do
    case "$1" in
        --built|--bundle)
            BUILT_APP="${2:-}"
            shift 2
            ;;
        --open)
            OPEN_AFTER=1
            shift
            ;;
        *)
            echo "Unknown option: $1" >&2
            exit 1
            ;;
    esac
done

if [ -z "$BUILT_APP" ]; then
    BUILT_APP="$(bash "$ROOT/scripts/build-app.sh" | tail -n 1)"
fi

if [ ! -d "$BUILT_APP" ]; then
    echo "Built bundle not found: $BUILT_APP" >&2
    exit 1
fi

TARGET="/Applications/iReel.app"
LEGACY_TARGET="/Applications/YTDLPStudio.app"
WAS_RUNNING=0

if pgrep -x "iReel" >/dev/null 2>&1 || pgrep -x "YTDLPStudio" >/dev/null 2>&1; then
    WAS_RUNNING=1
    osascript -e 'tell application id "com.zzusec.ireel" to quit' >/dev/null 2>&1 || true
    osascript -e 'tell application id "com.zzusec.ytdlpstudio" to quit' >/dev/null 2>&1 || true
    pkill -x "iReel" >/dev/null 2>&1 || true
    pkill -x "YTDLPStudio" >/dev/null 2>&1 || true
    sleep 0.5
fi

if [ -d "$LEGACY_TARGET" ]; then
    mv "$LEGACY_TARGET" "$HOME/.Trash/YTDLPStudio-$(date +%Y%m%d-%H%M%S).app"
fi

if [ -d "$TARGET" ]; then
    mv "$TARGET" "$HOME/.Trash/iReel-$(date +%Y%m%d-%H%M%S).app"
fi

ditto "$BUILT_APP" "$TARGET"
xattr -cr "$TARGET"
codesign --verify --deep --strict "$TARGET"

INSTALLED_VER="$(plutil -extract CFBundleShortVersionString raw "$TARGET/Contents/Info.plist")"
echo "Installed $TARGET (v$INSTALLED_VER)"

if [ "$WAS_RUNNING" -eq 1 ] || [ "$OPEN_AFTER" -eq 1 ]; then
    open -a "$TARGET"
fi
