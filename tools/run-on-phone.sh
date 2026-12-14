#!/usr/bin/env bash
# Build a debug APK and install+launch it on the connected phone (USB or Wi-Fi).
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
mkdir -p build
godot --headless --path . --export-debug "Android" build/game-debug.apk
pick_phone
adb install -r build/game-debug.apk
adb shell monkey -p com.tom.androidgame -c android.intent.category.LAUNCHER 1 >/dev/null
echo "Launched."
