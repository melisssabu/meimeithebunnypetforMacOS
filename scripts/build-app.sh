#!/bin/zsh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
APP_DIR="$PROJECT_DIR/build/MeiMeiPet.app"

if [[ -d "$APP_DIR" ]]; then
    rm -rf "$APP_DIR"
fi

mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
mkdir -p "$PROJECT_DIR/build/ModuleCache"
xcrun clang \
    -fobjc-arc \
    -fmodules \
    -fmodules-cache-path="$PROJECT_DIR/build/ModuleCache" \
    -O2 \
    -mmacosx-version-min=13.0 \
    -framework AppKit \
    -framework ServiceManagement \
    "$PROJECT_DIR/Sources/MeiMeiPet/main.m" \
    -o "$APP_DIR/Contents/MacOS/MeiMeiPet"
cp "$PROJECT_DIR/AppResources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$PROJECT_DIR/Sources/MeiMeiPet/Resources/mei-mei-spritesheet.png" \
   "$APP_DIR/Contents/Resources/mei-mei-spritesheet.png"

chmod +x "$APP_DIR/Contents/MacOS/MeiMeiPet"
xattr -cr "$APP_DIR"
codesign --force --deep --sign - "$APP_DIR"

echo "$APP_DIR"
