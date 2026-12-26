#!/bin/sh
set -eu
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_CONFIG_HOME="$tmp" XDG_RUNTIME_DIR="$tmp" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software
for lang in en_US ru_RU; do
    LANG="$lang.UTF-8" "$1" --smoke
done
