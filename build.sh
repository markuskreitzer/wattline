#!/bin/zsh
set -eu
cd "${0:A:h}"
destination="${1:-../Wattline.app}"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
target="$temp/Wattline.app"
export MACOSX_DEPLOYMENT_TARGET=14.0
mkdir -p "$target/Contents/MacOS" "$target/Contents/Resources"
cp Info.plist "$target/Contents/"
cp BatteryBar-LICENSE.txt "$target/Contents/Resources/"
swift Icon.swift "$temp/Wattline.iconset"
iconutil -c icns -o "$target/Contents/Resources/Wattline.icns" "$temp/Wattline.iconset"
clang -O2 -c Meter.c -o "$temp/Meter.o"
swiftc -O -import-objc-header Meter.h Sensors.swift Panel.swift main.swift "$temp/Meter.o" -o "$target/Contents/MacOS/Wattline"
codesign --force --sign - "$target"
codesign --verify --strict "$target"
ditto --noextattr "$target" "$destination"
codesign --verify "$destination"
