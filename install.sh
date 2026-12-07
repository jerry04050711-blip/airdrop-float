#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
app="隔空投送懸浮窗.app"
destination="/Applications/$app"
if [[ -e "$destination" || -L "$destination" ]]; then
    printf '安裝已停止，目的地已存在：%s\n' "$destination" >&2
    exit 1
fi
./build.sh
mkdir "$destination"
/usr/bin/ditto "$PWD/build/$app" "$destination"
/usr/bin/codesign --verify --strict "$destination"
printf '已安裝至 %s\n' "$destination"
