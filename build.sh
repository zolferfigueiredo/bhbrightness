#!/bin/sh
# Runs the tests, builds BeeHan Brightness.app and writes dist/BeeHanBrightness-<version>.dmg.
# `./build.sh app` stops at the unsigned dist/dmg/BeeHan Brightness.app, and `./build.sh dmg` signs that app and makes the DMG.
# Every intermediate (SwiftPM build, caches, module cache, TMPDIR) lives in one .cache/build.* dir, deleted on exit.
set -eu
cd "$(dirname "$0")"
MODE=${1:-all}
NAME=BeeHanBrightness
APPNAME="BeeHan Brightness"  # the app as you see it; NAME stays the program inside it and the DMG file
VERSION=1.4.0
APP="dist/dmg/$APPNAME.app"
DMG="dist/$NAME-$VERSION.dmg"

if [ "$MODE" != dmg ]; then
mkdir -p .cache
WORK=$(mktemp -d "$PWD/.cache/build.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
trap 'exit 130' INT TERM
export TMPDIR="$WORK/tmp" SWIFTPM_MODULECACHE_OVERRIDE="$WORK/modules" CLANG_MODULE_CACHE_PATH="$WORK/modules"
mkdir -p "$TMPDIR"
spm() {
  cmd=$1; shift
  swift "$cmd" --scratch-path "$WORK/build" --cache-path "$WORK/cache" --config-path "$WORK/config" \
    --security-path "$WORK/security" --manifest-cache none "$@"
}
spm test
# One universal binary for Apple silicon and Intel.
universal() { spm build -c release --arch arm64 --arch x86_64 "$@"; }
universal
BIN=$(universal --show-bin-path)

rm -rf dist/dmg
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/AppIcon.iconset"
cp "$BIN/$NAME" "$APP/Contents/MacOS/"
# icon.svg is full-bleed for the README; app icons leave a margin around the rounded square.
sed 's/viewBox="0 0 48 48"/viewBox="-6 -6 60 60"/' icon.svg > "$WORK/icon.svg"
sips -s format png -z 1024 1024 "$WORK/icon.svg" --out "$WORK/AppIcon.iconset/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.zolfer.beehanbrightness</string>
  <key>CFBundleName</key><string>$APPNAME</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
EOF
# Compiled, not run with swift: in a fresh virtual Mac, swift can end without an error and without drawing anything.
draw() { swiftc -module-cache-path "$WORK/modules" -o "$WORK/$1" "Icon/$1.swift" && "$WORK/$1" "$2"; }
# The DMG window's background lives inside the app, so the DMG shows nothing but the app and Applications.
draw make-dmg-background "$WORK/bg"
tiffutil -cathidpicheck "$WORK/bg/background.png" "$WORK/bg/background@2x.png" -out "$APP/Contents/Resources/dmg-background.tiff"
fi

[ "$MODE" != app ] || exit 0
[ -d "$APP" ] || { echo "$APP is missing: run ./build.sh app first." >&2; exit 1; }

# Notarization requires the hardened runtime and a secure timestamp. Without SIGN_ID the app is signed ad hoc.
codesign --force --options runtime ${SIGN_ID:+--timestamp} --sign "${SIGN_ID:--}" "$APP"
codesign --verify --strict "$APP"
ln -sfn /Applications dist/dmg/Applications

# The window's layout (background, icon spots) as Finder saved it, so no Finder window opens while a release builds.
# dmg/layout.sh makes it again when the background or the icon spots change.
cp dmg/layout.DS_Store dist/dmg/.DS_Store
hdiutil create -quiet -volname "$APPNAME" -srcfolder dist/dmg -format UDZO -ov "$DMG"
echo "Built $(pwd)/$DMG"
