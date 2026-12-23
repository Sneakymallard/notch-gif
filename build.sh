#!/bin/bash
# Builds Notch GIF.app and its Dynamic Island extension with the Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"
APP="Notch GIF.app"; A="$APP/Contents"; X="$A/PlugIns/NotchGIFActivity.appex"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
rm -rf "$APP"
mkdir -p "$A/MacOS" "$A/Resources" "$X/Contents/MacOS" "$tmp/AppIcon.iconset"
cp Info.plist "$A/Info.plist"; cp Extension/Info.plist "$X/Contents/Info.plist"
swiftc -O -target arm64-apple-macos27.3 -parse-as-library -module-name NotchGIF \
  Sources/App/*.swift Sources/Shared/*.swift -o "$A/MacOS/NotchGIF" & app=$!
swiftc -O -target arm64-apple-macos27.3 -parse-as-library -application-extension -module-name NotchGIFActivity \
  Extension/Widget.swift Sources/Shared/*.swift -Xlinker -e -Xlinker _NSExtensionMain -o "$X/Contents/MacOS/NotchGIFActivity" & ext=$!
wait "$app"; wait "$ext"
"$A/MacOS/NotchGIF" --icon "$tmp/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) "$tmp/icon.png" --out "$tmp/AppIcon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$tmp/AppIcon.iconset" -o "$A/Resources/AppIcon.icns"
codesign --force --sign - --entitlements Extension/sandbox.entitlements "$X"
codesign --force --sign - "$APP"
