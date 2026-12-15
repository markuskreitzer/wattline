#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./scripts/build.sh
destination=${1:-../Wattline.app}
[[ $(basename "$destination") == Wattline.app ]] || { echo "Expected a Wattline.app destination" >&2; exit 1; }
./scripts/install.sh build/Wattline.app "$(dirname "$destination")"
