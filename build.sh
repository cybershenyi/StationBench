#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/StationBench.app
mkdir -p "$app/Contents/"{MacOS,Resources} build/Gauge.iconset
bash compile StationBench
cp Info.plist "$app/Contents/"
cp build/StationBench "$app/Contents/MacOS/"
cp -R UI "$app/Contents/Resources/"
for n in 16 32 128 256 512; do
  for scale in 1 2; do
    suffix=""
    if [[ $scale = 2 ]]; then suffix=@2x; fi
    sips -Z "$((n*scale))" UI/StationBench.png --out "build/Gauge.iconset/icon_${n}x${n}${suffix}.png" >/dev/null
  done
done
iconutil -c icns build/Gauge.iconset -o "$app/Contents/Resources/Gauge.icns"
args=(--force --options runtime --entitlements rights.plist --sign "${SIGN_IDENTITY:--}")
if [[ -n "${SIGN_IDENTITY:-}" ]]; then args+=(--timestamp); fi
codesign "${args[@]}" "$app"
codesign --verify --deep --strict "$app"
