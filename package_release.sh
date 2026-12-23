#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT_DIR"

VERSION="1.2.0"
./build_app.sh

ZIP_NAME="DiskSlim-AI-${VERSION}-macOS-arm64.zip"
ZIP_PATH="$ROOT_DIR/dist/$ZIP_NAME"
SHA_PATH="${ZIP_PATH}.sha256"

rm -f "$ZIP_PATH" "$SHA_PATH"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$ROOT_DIR/dist/DiskSlim AI.app" "$ZIP_PATH"
(cd "$ROOT_DIR/dist" && /usr/bin/shasum -a 256 "$ZIP_NAME" > "${ZIP_NAME}.sha256")

cat "$SHA_PATH"
