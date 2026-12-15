#!/bin/bash
set -euo pipefail
app=$1
info="$app/Contents/Info.plist"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
[[ $(plutil -extract CFBundleShortVersionString raw "$info") == "$2" ]]
[[ $(plutil -extract LSMinimumSystemVersion raw "$info") == 14.0 ]]
[[ $(plutil -extract LSUIElement raw "$info") == true ]]
minimum=$(xcrun vtool -show-build "$app/Contents/MacOS/Wattline" | awk '$1=="minos" {print $2}')
[[ "$minimum" == "$(plutil -extract LSMinimumSystemVersion raw "$info")" ]] ||
    { echo "Mach-O minimum macOS $minimum differs from Info.plist" >&2; exit 1; }
[[ $(lipo -archs "$app/Contents/MacOS/Wattline") == arm64 ]]
[[ -s "$app/Contents/Resources/Wattline.icns" ]]
for file in LICENSE BatteryBar-LICENSE.txt; do cmp "$file" "$app/Contents/Resources/$file"; done
dir="$temp/Test Applications"
for attempt in 1 2; do
    ./scripts/install.sh "$app" "$dir"
    codesign --verify --strict "$dir/Wattline.app"
done
./scripts/uninstall.sh "$dir"
[[ ! -e "$dir/Wattline.app" ]]
mkdir "$dir/Wattline.app"
if ./scripts/install.sh "$app" "$dir" 2>/dev/null; then exit 1; fi
if ./scripts/uninstall.sh "$dir" 2>/dev/null; then exit 1; fi
[[ -d "$dir/Wattline.app" ]]
echo "Bundle, install, upgrade, uninstall and collision checks passed"
