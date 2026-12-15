#!/bin/bash
set -euo pipefail
dir=${1:-"$HOME/Applications"}
target="$dir/Wattline.app"
if [[ ! -e "$target" && ! -L "$target" ]]; then exit 0; fi
[[ ! -L "$target" && -x "$target/Contents/MacOS/Wattline" ]] &&
    [[ $(plutil -extract CFBundleIdentifier raw "$target/Contents/Info.plist") == local.wattline.meter ]] ||
    { echo "Refusing to remove an unrelated app or symlink" >&2; exit 1; }
rm -rf "$target"
echo "Uninstalled $target"
