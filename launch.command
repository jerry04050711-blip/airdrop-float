#!/bin/bash
set -euo pipefail
app="/Applications/隔空投送懸浮窗.app"
if [[ ! -d "$app" ]]; then
    app="$(cd -- "$(dirname -- "$0")" && pwd)/build/隔空投送懸浮窗.app"
fi
if [[ ! -d "$app" ]]; then
    printf '找不到「隔空投送懸浮窗.app」，請先執行 ./build.sh 或 ./install.sh。\n' >&2
    exit 1
fi
exec open "$app"
