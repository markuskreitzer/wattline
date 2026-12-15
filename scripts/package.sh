#!/bin/bash
set -euo pipefail
app=${1:?Expected an app}
version=${2:?Expected a version}
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist") == "$version" ]]
archive="Wattline-$version-arm64.zip"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
ditto -c -k --keepParent --norsrc "$app" "$temp/$archive"
ditto -x -k "$temp/$archive" "$temp/extracted"
codesign --verify --strict "$temp/extracted/Wattline.app"
mkdir -p dist
mv "$temp/$archive" dist/
cd dist
shasum -a 256 "$archive" > SHA256SUMS
shasum -a 256 -c SHA256SUMS
