#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

export TMPDIR="/tmp"
export SWIFT_MODULECACHE_PATH="/tmp/swift-modcache"
export CLANG_MODULE_CACHE_PATH="/tmp/clang-modcache"

if [[ ! -f "$ROOT_DIR/AppIcon.icns" ]]; then
  /usr/bin/swift -module-cache-path /tmp/swift-modcache "$ROOT_DIR/tools/generate_app_icon.swift" "$ROOT_DIR"
fi

/usr/bin/swift build -c release --disable-sandbox

BIN_PATH="$(/usr/bin/swift build -c release --disable-sandbox --show-bin-path)/DiskSlimAI"
APP_DIR="$ROOT_DIR/dist/DiskSlim AI.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN_PATH" "$APP_DIR/Contents/MacOS/DiskSlimAI"
chmod +x "$APP_DIR/Contents/MacOS/DiskSlimAI"
/usr/bin/strip -x "$APP_DIR/Contents/MacOS/DiskSlimAI"
cp "$ROOT_DIR/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$ROOT_DIR/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

for loc in en de ja es fr zh-Hans pt ko; do
  mkdir -p "$APP_DIR/Contents/Resources/${loc}.lproj"
  printf '/* DiskSlim AI (%s) */\n"CFBundleDisplayName" = "DiskSlim AI";\n' "$loc" > "$APP_DIR/Contents/Resources/${loc}.lproj/InfoPlist.strings"
done

/usr/bin/codesign --force --deep --options runtime --sign - "$APP_DIR"
/usr/bin/codesign -v --deep "$APP_DIR"
echo "Built & signed: $APP_DIR"
