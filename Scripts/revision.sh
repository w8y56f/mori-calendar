#!/bin/sh
set -eu
cd "$SRCROOT"
revision="未知提交"
if commit=$(git rev-parse --short HEAD 2>/dev/null) &&
   changes=$(git status --porcelain --untracked-files=normal 2>/dev/null); then
  revision="$commit"
  if [ -n "$changes" ]; then
    revision="$revision - dirty"
  fi
fi
mkdir -p "$(dirname "$SCRIPT_OUTPUT_FILE_0")"
printf '%s' "$revision" > "$SCRIPT_OUTPUT_FILE_0"
