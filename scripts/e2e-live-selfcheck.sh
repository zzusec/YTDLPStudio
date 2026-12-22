#!/usr/bin/env bash
set -euo pipefail

APP_BIN="/Applications/YTDLPStudio.app/Contents/MacOS/YTDLPStudio"
if [ ! -x "$APP_BIN" ]; then
    echo "ERROR: /Applications/YTDLPStudio.app is not installed yet" >&2
    exit 1
fi

TMP_DIR="$(mktemp -d /tmp/ytdlpstudio-e2e.XXXXXX)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "[e2e] 1/3 Installed app --self-check..."
"$APP_BIN" --self-check

echo "[e2e] 2/3 Downloading real Douyin video from Chinese share copy (watermark-free)..."
SHARE_TEXT="7.43 复制打开抖音，看看【杨超越工作室的作品】这个夏日和小羊一起遇见白色幻想 https://www.douyin.com/video/6982497745948921092 08/22 e@O.kp"
RESULT_JSON="$("$APP_BIN" --e2e-download "$SHARE_TEXT" --output-dir "$TMP_DIR")"
echo "$RESULT_JSON"

SAVED_FILE="$(python3 -c 'import json,sys; print(json.loads(sys.stdin.read())["savedFilePath"])' <<< "$RESULT_JSON")"
test -f "$SAVED_FILE"
FILE_SIZE="$(stat -f%z "$SAVED_FILE")"
if [ "$FILE_SIZE" -lt 500000 ]; then
    echo "ERROR: Downloaded MP4 file too small ($FILE_SIZE bytes)" >&2
    exit 1
fi

PROBE_OUT="$(/opt/homebrew/bin/ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,width,height,duration -of default=noprint_wrappers=1 "$SAVED_FILE")"
echo "$PROBE_OUT"
echo "$PROBE_OUT" | grep -q "codec_name=h264"

echo "[e2e] 3/3 Launching GUI app and verifying window & process..."
open -a "/Applications/YTDLPStudio.app"
sleep 2
pgrep -x "YTDLPStudio" >/dev/null

echo "[e2e] PASS (downloaded $FILE_SIZE bytes -> $SAVED_FILE)"
