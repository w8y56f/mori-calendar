#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=w8y56f/mori-calendar
test "$(gh repo view "$repo" --json visibility -q .visibility)" = PUBLIC
test "$(plutil -extract PublicFeed raw App/Info.plist)" = true
test -z "$(git status --porcelain)"
test "$(git rev-parse HEAD)" = "$(git ls-remote origin refs/heads/main | cut -f1)"
v=$(xmllint --xpath 'string(//*[local-name()="shortVersionString"])' build/appcast.xml)
dmg="MoriCalendar-$v-universal.dmg"
url=$(xmllint --xpath 'string(//*[local-name()="enclosure"]/@url)' build/appcast.xml)
test "$url" = "https://github.com/$repo/releases/download/v$v/$dmg"
bash Scripts/verify-universal.sh "build/$dmg"
build/DD/SourcePackages/artifacts/sparkle/sparkle/bin/sign_update --verify --account mori-calendar "build/$dmg" "$(xmllint --xpath 'string(//*[local-name()="enclosure"]/@*[local-name()="edSignature"])' build/appcast.xml)"
gh release create "v$v" "build/$dmg" -R "$repo" --target "$(git rev-parse HEAD)" --title "Mori Calendar $v" --notes "macOS 15 及以上个人使用版，支持 Apple Silicon 和 Intel（Universal）。使用本机 Apple Development 签名，未经公证。请将应用拖入应用程序目录。"
gh release download "v$v" -R "$repo" -p "$dmg" -O - | cmp "build/$dmg" -
bash Scripts/publish-file.sh updates
