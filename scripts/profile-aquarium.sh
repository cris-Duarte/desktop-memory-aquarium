#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

app=".build/Aquarium Profile.app"
results="${AQUARIUM_PROFILE_RESULTS:-.build/desktop-profile.jsonl}"
identifier=com.crisduarte.desktopmemoryaquarium.profile
optimization=-O
if [[ "${AQUARIUM_PANEL_CHECKS:-0}" == 1 ]]; then
    app=".build/Aquarium Checks.app"
    results=".build/desktop-checks.jsonl"
    identifier=com.crisduarte.desktopmemoryaquarium.checks
    optimization=-Onone
fi
mkdir -p "$app/Contents/MacOS" .build/ModuleCache "$(dirname "$results")"
sources=()
for source in DesktopMemoryAquarium/*.swift; do
    if [[ "$source" != */DesktopMemoryAquariumApp.swift ]]; then
        sources+=("$source")
    fi
done

xcrun --sdk macosx swiftc \
    "$optimization" -parse-as-library -swift-version 6 -D DEBUG \
    -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    -module-cache-path .build/ModuleCache \
    "${sources[@]}" Tests/AquariumProfileApp.swift Tests/DesktopPanelChecks.swift \
    -o "$app/Contents/MacOS/DesktopMemoryAquarium"

cp DesktopMemoryAquarium/Info.plist "$app/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string "$identifier" "$app/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "Aquarium Profile" "$app/Contents/Info.plist"
plutil -replace CFBundleName -string "Aquarium Profile" "$app/Contents/Info.plist"
codesign --force --sign - "$app"

profile_dir=$(mktemp -d "${TMPDIR:-/tmp}/aquarium-profile.XXXXXX")
trap 'rm -f "$profile_dir/aquarium.json"; rmdir "$profile_dir"' EXIT
cp Tests/Fixtures/aquarium-50.json "$profile_dir/aquarium.json"

printf 'Testing 50 fish. Leave desktop space visible during the runs.\nResults: %s\n' "$results"
: > "$results"
AQUARIUM_DATA_DIRECTORY="$profile_dir" "$app/Contents/MacOS/DesktopMemoryAquarium" | tee "$results"
grep -q '"event":"complete"' "$results"
