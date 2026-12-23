#!/bin/bash
# Builds the app, checks its signature and runs its self-test in a temporary folder.
set -euo pipefail
cd "$(dirname "$0")"
if command -v shellcheck >/dev/null; then shellcheck ./*.sh; fi
plutil -lint -s Info.plist Extension/Info.plist Extension/sandbox.entitlements
./build.sh
codesign --verify --deep --strict "Notch GIF.app"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
NOTCHGIF_DIR="$tmp" "Notch GIF.app/Contents/MacOS/NotchGIF" --selftest
echo "All checks passed."
