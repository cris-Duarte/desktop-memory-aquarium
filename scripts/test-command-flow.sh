#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p .build/ModuleCache

xcrun --sdk macosx swiftc \
    -parse-as-library -swift-version 6 \
    -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(xcrun --sdk macosx --show-sdk-path)" \
    -module-cache-path .build/ModuleCache \
    DesktopMemoryAquarium/Fish.swift \
    DesktopMemoryAquarium/FishRepository.swift \
    DesktopMemoryAquarium/AquariumModel.swift \
    DesktopMemoryAquarium/AquariumMotion.swift \
    DesktopMemoryAquarium/DesktopServices.swift \
    DesktopMemoryAquarium/FishClipboard.swift \
    Tests/CommandFlowChecks.swift \
    Tests/FishLifecycleChecks.swift \
    Tests/AquariumMotionChecks.swift \
    -o .build/command-flow-checks

.build/command-flow-checks
