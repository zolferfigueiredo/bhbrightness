#!/bin/sh
set -eu
cd "$(dirname "$0")"
NAME=BeeHanBrightness
APPNAME="BeeHan Brightness"  # the app as you see it; NAME stays the program inside it and the DMG file
VERSION=$(sed -n 's/^VERSION=//p' build.sh)
WORK="$PWD/.cache/run"
export TMPDIR="$WORK/tmp" SWIFTPM_MODULECACHE_OVERRIDE="$WORK/modules" CLANG_MODULE_CACHE_PATH="$WORK/modules"
mkdir -p "$TMPDIR"
debug() {
  swift build --scratch-path "$WORK/build" --cache-path "$WORK/cache" --config-path "$WORK/config" \
    --security-path "$WORK/security" --manifest-cache none "$@"
}
# A bundle, not a bare binary, so the Dock and About show the icon and version.
APP="$WORK/$APPNAME.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
debug
# A new file rather than cp over the old one: macOS remembers the old binary's signature and kills the new one (Killed: 9).
rm -f "$APP/Contents/MacOS/$NAME"
cp "$(debug --show-bin-path)/$NAME" "$APP/Contents/MacOS/"
# Same icon as build.sh.
T=$(mktemp -d "$WORK/icon.XXXXXX")
mkdir "$T/AppIcon.iconset"
sed 's/viewBox="0 0 48 48"/viewBox="-6 -6 60 60"/' icon.svg > "$T/icon.svg"
sips -s format png -z 1024 1024 "$T/icon.svg" --out "$T/AppIcon.iconset/icon_512x512@2x.png" >/dev/null
iconutil -c icns "$T/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
rm -r "$T"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.beehanbrightness</string>
  <key>CFBundleName</key><string>$APPNAME</string>
  <key>CFBundleExecutable</key><string>$NAME</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSUIElement</key><true/>
</dict></plist>
EOF
# Two instances would fight over gamma and the brightness keys. Only now, so a failed build leaves the running one alone.
# -U: another user's copy is theirs, and can't be quit from here.
pkill -x -U "$(id -u)" "$NAME" || true
while pgrep -x -U "$(id -u)" "$NAME" >/dev/null; do sleep 0.2; done
# Run the binary itself, not through open: TCC then attributes Accessibility to the terminal, so grant it there.
exec "$APP/Contents/MacOS/$NAME" "$@"
