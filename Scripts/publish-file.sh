#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
case "$1" in
 holidays) file=holidays.json; source=App/$file
 swiftc App/Calendar.swift Tests/main.swift -o build/tests && build/tests || exit 1 ;;
 updates) file=appcast.xml; source=build/$file; xmllint --noout "$source" ;;
 *) exit 2 ;;
esac
remote=$(git remote get-url origin)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
if git ls-remote --exit-code --heads origin "$1" >/dev/null; then
 git clone --single-branch -b "$1" "$remote" "$tmp"
else
 git init -b "$1" "$tmp"
 git -C "$tmp" remote add origin "$remote"
fi
cp "$source" "$tmp/$file"
git -C "$tmp" add "$file"
if ! git -C "$tmp" diff --cached --quiet; then
 git -C "$tmp" commit -m "Update $file"
 git -C "$tmp" push origin "$1"
fi
gh api "repos/w8y56f/mori-calendar/contents/$file?ref=$1" -H "Accept: application/vnd.github.raw+json" | cmp "$source" -
