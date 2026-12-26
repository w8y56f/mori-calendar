#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
if [[ "${1:-}" == --universal ]]; then
  set -- -destination 'generic/platform=macOS' 'ARCHS=arm64 x86_64' ONLY_ACTIVE_ARCH=NO
else
  set -- -destination 'platform=macOS'
fi
xcodebuild -scheme MoriCalendar -configuration Release -derivedDataPath build/DD "$@" build >build/build.log || { tail -30 build/build.log; exit 1; }
