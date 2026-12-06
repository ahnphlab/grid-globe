#!/bin/zsh
set -euo pipefail

IOS_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$IOS_DIR/.." && pwd)"
MACOS_DATA="$REPO_ROOT/macos/build/Grid Globe.app/Contents/Resources/Data"
OUT_DATA="$IOS_DIR/Resources/Data"
MODCACHE="/tmp/grid-globe-swift-modcache"

mkdir -p "$OUT_DATA/drift" "$OUT_DATA/EraPlates" "$MODCACHE"

echo "1/3 Populating iOS/iPadOS scientific datasets..."
if [ -f "$MACOS_DATA/globe_data.json" ] && [ -f "$MACOS_DATA/present_terrain.bin" ] && [ -f "$MACOS_DATA/drift/drift_terrain.bin" ]; then
    cp "$MACOS_DATA/globe_data.json" "$OUT_DATA/globe_data.json"
    cp "$MACOS_DATA/present_terrain.bin" "$OUT_DATA/present_terrain.bin"
    cp "$MACOS_DATA/drift/drift_terrain.bin" "$OUT_DATA/drift/drift_terrain.bin"
else
    python3 - "$REPO_ROOT/globe/index.html" "$OUT_DATA/globe_data.json" <<'PY'
import sys, re, json
html = open(sys.argv[1], encoding='utf-8').read()
gd = json.loads(re.search(r'<script type="application/json" id="gridData">(.*?)</script>', html, re.S).group(1))
md = json.loads(re.search(r'<script type="application/json" id="maskData">(.*?)</script>', html, re.S).group(1))
out = {'W': gd['W'], 'H': gd['H'], 'c128': gd['c128'], 'c64': gd['c64'], 'mask128': md['c128'], 'mask64': md['c64']}
json.dump(out, open(sys.argv[2], 'w', encoding='utf-8'), separators=(',', ':'))
PY
    swift -O -module-cache-path "$MODCACHE" "$REPO_ROOT/macos/Resources/make_terrain.swift" "$REPO_ROOT/maps/world-rect-map.svg" "$OUT_DATA/present_terrain.bin"
    swift -O -module-cache-path "$MODCACHE" "$REPO_ROOT/macos/Resources/make_drift_terrain.swift" "$REPO_ROOT/drift/frames.json" "$OUT_DATA/drift/drift_terrain.bin"
fi

cp "$REPO_ROOT/drift/capitals.json" "$OUT_DATA/drift/"
cp "$REPO_ROOT/drift/borders.json" "$OUT_DATA/drift/"
cp "$REPO_ROOT/drift/flags.png" "$OUT_DATA/drift/"

if [ -d "$REPO_ROOT/macos/Resources/EraPlates" ]; then
    cp "$REPO_ROOT/macos/Resources/EraPlates/"* "$OUT_DATA/EraPlates/"
fi

echo "2/3 Generating 1024x1024 iOS/iPadOS & macOS AppIcons..."
ICON_OUT="$IOS_DIR/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
swift -module-cache-path "$MODCACHE" "$REPO_ROOT/macos/Resources/make_icon.swift" "$ICON_OUT" "$OUT_DATA/globe_data.json" --ios

MAC_ICONSET="$IOS_DIR/macOS/Assets-macOS.xcassets/AppIcon.appiconset"
mkdir -p "$MAC_ICONSET"
swift -module-cache-path "$MODCACHE" "$REPO_ROOT/macos/Resources/make_icon.swift" "$MAC_ICONSET/icon_512x512@2x.png" "$OUT_DATA/globe_data.json"
sips -z 16 16 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_16x16.png" >/dev/null
sips -z 32 32 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_16x16@2x.png" >/dev/null
sips -z 32 32 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_32x32.png" >/dev/null
sips -z 64 64 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_32x32@2x.png" >/dev/null
sips -z 128 128 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_128x128.png" >/dev/null
sips -z 256 256 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_128x128@2x.png" >/dev/null
sips -z 256 256 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_256x256.png" >/dev/null
sips -z 512 512 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_256x256@2x.png" >/dev/null
sips -z 512 512 "$MAC_ICONSET/icon_512x512@2x.png" --out "$MAC_ICONSET/icon_512x512.png" >/dev/null

echo "3/3 Done! iOS/iPadOS resources ready:"
du -sh "$OUT_DATA" "$ICON_OUT"
