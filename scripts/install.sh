#!/bin/sh
# Builds BeeHan Brightness with build.sh, installs it in /Applications (Launch at login needs it there) and opens it.
set -eu
cd "$(dirname "$0")/.."
APP="/Applications/BeeHan Brightness.app"

# A certificate identity (not ad-hoc) keeps the Accessibility grant across rebuilds. The Developer ID signs when it's
# here, so macOS sees the same app as the release.
SIGN_ID=${SIGN_ID-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: .*\)"$/\1/p' | sed -n 1p)}
SIGN_ID=${SIGN_ID:-Apple Development} ./scripts/build.sh

pkill -x -U "$(id -u)" BeeHanBrightness || true
while pgrep -x -U "$(id -u)" BeeHanBrightness >/dev/null; do sleep 0.2; done
rm -rf "$APP"
ditto "dist/dmg/BeeHan Brightness.app" "$APP"
# Launch through LaunchServices: running the bare binary makes TCC attribute it to Terminal.
open "$APP"
echo "BeeHan Brightness installed and running"
