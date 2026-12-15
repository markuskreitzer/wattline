#!/bin/bash
set -euo pipefail
source_app=${1:?Expected source app}
dir=${2:-"$HOME/Applications"}
target="$dir/Wattline.app"
check() {
    [[ -d "$1" && ! -L "$1" && -x "$1/Contents/MacOS/Wattline" ]] &&
    [[ $(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist") == local.wattline.meter ]] &&
    codesign --verify "$1"
}
check "$source_app" || { echo "Invalid source bundle" >&2; exit 1; }
mkdir -p "$dir"
if [[ -e "$target" || -L "$target" ]]; then
    check "$target" || { echo "Refusing to replace an unrelated or invalid app" >&2; exit 1; }
    [[ ! "$target" -ef "$source_app" ]] || exit 0
fi
temp=$(mktemp -d "$dir/.wattline.XXXXXXXX")
cleanup() {
    if [[ -d "$temp/old.app" && ! -e "$target" ]]; then mv "$temp/old.app" "$target" || return 1; fi
    rm -rf "$temp"
}
trap cleanup EXIT
cp -RX "$source_app" "$temp/new.app"
check "$temp/new.app"
if [[ -d "$target" ]]; then mv "$target" "$temp/old.app"; fi
mv "$temp/new.app" "$target"
echo "Installed $target"
