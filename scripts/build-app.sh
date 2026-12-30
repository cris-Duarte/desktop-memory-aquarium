#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

app=".build/Desktop Memory Aquarium.app"
executables="$app/Contents/MacOS"
mkdir -p "$executables" .build/ModuleCache

xcrun --sdk macosx swiftc \
    -parse-as-library -swift-version 6 -D DEBUG \
    -module-name DesktopMemoryAquarium \
    -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    -module-cache-path .build/ModuleCache \
    DesktopMemoryAquarium/*.swift \
    -o "$executables/DesktopMemoryAquarium"

cp DesktopMemoryAquarium/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - --entitlements DesktopMemoryAquarium/Aquarium.entitlements "$app"
printf 'Built %s\n' "$app"
