#!/bin/zsh
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BUILD_DIR="$SCRIPT_DIR/build"
APP_BUNDLE="$BUILD_DIR/Grid Globe.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RES_DIR="$CONTENTS/Resources"
DATA_DIR="$RES_DIR/Data"
MODCACHE="/tmp/grid-globe-swift-modcache"

mkdir -p "$MACOS_DIR" "$DATA_DIR/drift" "$DATA_DIR/maps" "$DATA_DIR/EraPlates" "$MODCACHE"

echo "1/5 Extracting present-day globe grid data & 1024x512 terrain atlas..."
python3 - "$REPO_ROOT/globe/index.html" "$DATA_DIR/globe_data.json" <<'PY'
import sys, re, json
html = open(sys.argv[1], encoding='utf-8').read()
gd = json.loads(re.search(r'<script type="application/json" id="gridData">(.*?)</script>', html, re.S).group(1))
md = json.loads(re.search(r'<script type="application/json" id="maskData">(.*?)</script>', html, re.S).group(1))
out = {
    'W': gd['W'],
    'H': gd['H'],
    'c128': gd['c128'],
    'c64': gd['c64'],
    'mask128': md['c128'],
    'mask64': md['c64'],
}
json.dump(out, open(sys.argv[2], 'w', encoding='utf-8'), separators=(',', ':'))
PY
swift -O -module-cache-path "$MODCACHE" "$SCRIPT_DIR/Resources/make_terrain.swift" "$REPO_ROOT/maps/world-rect-map.svg" "$DATA_DIR/present_terrain.bin"
swift -O -module-cache-path "$MODCACHE" "$SCRIPT_DIR/Resources/make_drift_terrain.swift" "$REPO_ROOT/drift/frames.json" "$DATA_DIR/drift/drift_terrain.bin"

echo "2/5 Copying shared scientific datasets, Era Plates & Metal shaders..."
cp "$REPO_ROOT/drift/frames.json" "$DATA_DIR/drift/"
cp "$REPO_ROOT/drift/capitals.json" "$DATA_DIR/drift/"
cp "$REPO_ROOT/drift/borders.json" "$DATA_DIR/drift/"
cp "$REPO_ROOT/drift/flags.png" "$DATA_DIR/drift/"
cp "$REPO_ROOT/maps/"*.png "$REPO_ROOT/maps/"*.svg "$DATA_DIR/maps/"
if [ -d "$SCRIPT_DIR/Resources/EraPlates" ]; then
    cp "$SCRIPT_DIR/Resources/EraPlates/"* "$DATA_DIR/EraPlates/"
fi
cp "$SCRIPT_DIR/Sources/Shaders.metal" "$RES_DIR/Shaders.metal"
if xcrun -sdk macosx --find metal >/dev/null 2>&1; then
    xcrun -sdk macosx metal -O2 -target air64-apple-macos14.0 -c "$SCRIPT_DIR/Sources/Shaders.metal" -o "$MODCACHE/Shaders.air" \
        && xcrun -sdk macosx metallib "$MODCACHE/Shaders.air" -o "$RES_DIR/default.metallib" || true
fi
cp "$SCRIPT_DIR/Resources/Info.plist" "$CONTENTS/Info.plist"

echo "3/5 Generating macOS AppIcon.icns..."
ICONSET="$BUILD_DIR/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
swift -module-cache-path "$MODCACHE" "$SCRIPT_DIR/Resources/make_icon.swift" "$BUILD_DIR/icon1024.png" "$DATA_DIR/globe_data.json"
for sz in 16 32 64 128 256 512 1024; do
    sips -z $sz $sz "$BUILD_DIR/icon1024.png" --out "$ICONSET/icon_${sz}.png" >/dev/null
done
python3 - "$ICONSET" "$RES_DIR/AppIcon.icns" <<'PY'
import sys, struct, os
src_dir, out_icns = sys.argv[1], sys.argv[2]
chunks = [
    (b'icp4', 'icon_16.png'), (b'icp5', 'icon_32.png'), (b'icp6', 'icon_64.png'),
    (b'ic07', 'icon_128.png'), (b'ic08', 'icon_256.png'), (b'ic09', 'icon_512.png'),
    (b'ic10', 'icon_1024.png'), (b'ic11', 'icon_32.png'), (b'ic12', 'icon_64.png'),
    (b'ic13', 'icon_256.png'), (b'ic14', 'icon_512.png'),
]
body = bytearray()
for code, fname in chunks:
    data = open(os.path.join(src_dir, fname), 'rb').read()
    body += code + struct.pack('>I', len(data) + 8) + data
with open(out_icns, 'wb') as f:
    f.write(b'icns' + struct.pack('>I', len(body) + 8) + body)
PY
rm -rf "$ICONSET" "$BUILD_DIR/icon1024.png"

echo "4/5 Compiling native Apple Silicon SwiftUI + Metal binary..."
SDK_PATH="$(xcrun --show-sdk-path)"
swiftc \
    -O -whole-module-optimization \
    -module-cache-path "$MODCACHE" \
    -sdk "$SDK_PATH" \
    -target arm64-apple-macosx14.0 \
    -framework SwiftUI \
    -framework AppKit \
    -framework Metal \
    -framework MetalKit \
    -framework QuartzCore \
    -framework UniformTypeIdentifiers \
    "$SCRIPT_DIR/Sources/Localization.swift" \
    "$SCRIPT_DIR/Sources/CosmicTimelineData.swift" \
    "$SCRIPT_DIR/Sources/CosmicScaleData.swift" \
    "$SCRIPT_DIR/Sources/FutureClimateData.swift" \
    "$SCRIPT_DIR/Sources/HumanLineageData.swift" \
    "$SCRIPT_DIR/Sources/DataModels.swift" \
    "$SCRIPT_DIR/Sources/AppState.swift" \
    "$SCRIPT_DIR/Sources/CosmicSceneRenderer.swift" \
    "$SCRIPT_DIR/Sources/MetalGlobeRenderer.swift" \
    "$SCRIPT_DIR/Sources/MetalGlobeView.swift" \
    "$SCRIPT_DIR/Sources/GlassDesignSystem.swift" \
    "$SCRIPT_DIR/Sources/TimeColumnView.swift" \
    "$SCRIPT_DIR/Sources/CosmicTimelineView.swift" \
    "$SCRIPT_DIR/Sources/CosmicScalePanel.swift" \
    "$SCRIPT_DIR/Sources/FutureClimatePanel.swift" \
    "$SCRIPT_DIR/Sources/HumanLineagePanel.swift" \
    "$SCRIPT_DIR/Sources/EraFaunaView.swift" \
    "$SCRIPT_DIR/Sources/InspectorView.swift" \
    "$SCRIPT_DIR/Sources/MapsGalleryView.swift" \
    "$SCRIPT_DIR/Sources/ContentView.swift" \
    "$SCRIPT_DIR/Sources/GridGlobeApp.swift" \
    -o "$MACOS_DIR/GridGlobe"

echo "5/5 Code signing app bundle (ad-hoc)..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Done! Built: $APP_BUNDLE"
du -sh "$APP_BUNDLE"
