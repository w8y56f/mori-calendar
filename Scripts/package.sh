#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc App/Calendar.swift Tests/main.swift -o build/tests
build/tests
bash Scripts/build.sh --universal
app="build/DD/Build/Products/Release/Mori Calendar.app"
bash Scripts/verify-universal.sh "$app"
v=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
b=$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/Mori Calendar.app"
ln -s /Applications "$stage/Applications"
dmg="MoriCalendar-$v-universal.dmg"
hdiutil create -ov -fs HFS+ -format UDZO -volname "Mori Calendar" -srcfolder "$stage" "build/$dmg"
hdiutil verify "build/$dmg"
sign=build/DD/SourcePackages/artifacts/sparkle/sparkle/bin/sign_update
sig=$("$sign" --account mori-calendar "build/$dmg")
cat >build/appcast.xml <<XML
<?xml version="1.0" encoding="UTF-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
<channel><title>Mori Calendar</title>
<item>
<title>Mori Calendar $v</title>
<sparkle:version>$b</sparkle:version>
<sparkle:shortVersionString>$v</sparkle:shortVersionString>
<sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
<enclosure url="https://github.com/w8y56f/mori-calendar/releases/download/v$v/$dmg" $sig type="application/octet-stream"/>
</item></channel></rss>
XML
"$sign" --verify --account mori-calendar "build/$dmg" "$(xmllint --xpath 'string(//*[local-name()="enclosure"]/@*[local-name()="edSignature"])' build/appcast.xml)"
