#!/bin/bash
set -euo pipefail
target=${1:?Expected an app or DMG path}
if [[ "$target" == *.dmg ]]; then
  mount=$(mktemp -d)
  trap 'rmdir "$mount"' EXIT
  hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$target" >/dev/null
  trap 'hdiutil detach "$mount" >/dev/null && rmdir "$mount"' EXIT
  target="$mount/Mori Calendar.app"
fi

verify_binary() {
  if ! xcrun lipo "$1" -verify_arch arm64 x86_64; then
    echo "缺少 arm64 或 x86_64 架构：$1" >&2
    exit 1
  fi
  printf 'Universal: %s\n' "$1"
}

main="$target/Contents/MacOS/Mori Calendar"
verify_binary "$main"
codesign --verify --deep --strict --all-architectures "$target"
files=$(find "$target/Contents" -type f)
while IFS= read -r path; do
  [[ "$path" != "$main" ]] || continue
  kind=$(file -b "$path")
  if [[ "$kind" == *Mach-O* ]]; then
    verify_binary "$path"
  fi
done <<< "$files"
