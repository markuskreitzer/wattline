#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -m) == arm64 ]] || { echo "Build on Apple silicon using a native shell." >&2; exit 1; }
MACOSX_DEPLOYMENT_TARGET=$(plutil -extract LSMinimumSystemVersion raw Resources/Info.plist)
export MACOSX_DEPLOYMENT_TARGET
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
app="$temp/Wattline.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build
cp Resources/Info.plist "$app/Contents/"
cp LICENSE BatteryBar-LICENSE.txt "$app/Contents/Resources/"
xcrun swift Resources/Icon.swift "$temp/Wattline.iconset"
iconutil -c icns -o "$app/Contents/Resources/Wattline.icns" "$temp/Wattline.iconset"
xcrun clang -arch arm64 -Wall -Wextra -Werror -O2 -c Sources/Sensors/Meter.c -o "$temp/Meter.o"
xcrun swiftc -target "arm64-apple-macosx$MACOSX_DEPLOYMENT_TARGET" -O -warnings-as-errors -import-objc-header Sources/Sensors/Meter.h \
    Sources/Sensors/Sensors.swift Sources/UI/Panel.swift Sources/App/main.swift "$temp/Meter.o" \
    -o "$app/Contents/MacOS/Wattline"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
rm -rf build/Wattline.app
ditto --noextattr "$app" build/Wattline.app
codesign --verify build/Wattline.app
