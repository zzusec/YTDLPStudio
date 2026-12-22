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

TARGET="/Applications/iDown.app"
WAS_RUNNING=0

for proc_name in iDown iReel YTDLPStudio; do
    if pgrep -x "$proc_name" >/dev/null 2>&1; then
        WAS_RUNNING=1
    fi
done

if [ "$WAS_RUNNING" -eq 1 ]; then
    osascript -e 'tell application id "com.zzusec.idown" to quit' >/dev/null 2>&1 || true
    osascript -e 'tell application id "com.zzusec.ireel" to quit' >/dev/null 2>&1 || true
    osascript -e 'tell application id "com.zzusec.ytdlpstudio" to quit' >/dev/null 2>&1 || true
    pkill -x "iDown" >/dev/null 2>&1 || true
    pkill -x "iReel" >/dev/null 2>&1 || true
    pkill -x "YTDLPStudio" >/dev/null 2>&1 || true
    sleep 0.5
fi

for old_bundle in "/Applications/iReel.app" "/Applications/YTDLPStudio.app" "$TARGET"; do
    if [ -d "$old_bundle" ]; then
        base_name="$(basename "$old_bundle" .app)"
        mv "$old_bundle" "$HOME/.Trash/${base_name}-$(date +%Y%m%d-%H%M%S).app"
    fi
done

ditto "$BUILT_APP" "$TARGET"
xattr -cr "$TARGET"
codesign --verify --deep --strict "$TARGET"

INSTALLED_VER="$(plutil -extract CFBundleShortVersionString raw "$TARGET/Contents/Info.plist")"
echo "Installed $TARGET (v$INSTALLED_VER)"

if [ "$WAS_RUNNING" -eq 1 ] || [ "$OPEN_AFTER" -eq 1 ]; then
    open -a "$TARGET"
fi
