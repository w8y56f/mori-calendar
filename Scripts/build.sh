#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
xcodebuild -scheme MoriCalendar -configuration Release -derivedDataPath build/DD -destination 'platform=macOS' build >build/build.log || { tail -30 build/build.log; exit 1; }
