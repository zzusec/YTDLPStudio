#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "[regression] 1/2 Running SwiftPM unit test suite..."
swift test

echo "[regression] 2/2 Verifying Douyin watermark-free metadata extraction via bundled plugin..."
META_JSON="$(/opt/homebrew/bin/yt-dlp --no-update --plugin-dirs "$ROOT/Resources/yt_dlp_plugins" --dump-single-json --no-download "https://www.douyin.com/video/6982497745948921092")"
python3 -c '
import json, sys
d = json.loads(sys.stdin.read())
assert d["id"] == "6982497745948921092", d.get("id")
assert len(d.get("formats", [])) >= 2, "Expected multiple watermark-free formats"
assert any("play/?" in f["url"] or "/play/" in f["url"] for f in d["formats"]), "Expected watermark-free play URL"
print("[regression] Verified Douyin video:", d["title"], "| formats:", len(d["formats"]))
' <<< "$META_JSON"

echo "[regression] PASS"
