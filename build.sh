#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"
arch="$(uname -m)"
app="$PWD/build/隔空投送懸浮窗.app"
mkdir -p "$app/Contents/MacOS" "$PWD/build/tmp"
export TMPDIR="$PWD/build/tmp"
cp Info.plist "$app/Contents/Info.plist"
swiftc -swift-version 6 -target "${arch}-apple-macos14" -module-cache-path "$PWD/build/module-cache" \
    App.swift -o "$app/Contents/MacOS/AirDropFloat"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
printf '%s\n' "$app/Contents/MacOS/AirDropFloat"
