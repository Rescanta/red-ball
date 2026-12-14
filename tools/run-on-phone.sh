#!/usr/bin/env bash
# Build the phone APK and install+launch it on the real phone (USB or Wi-Fi).
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
tools/build-apk.sh "Android" build/game-debug.apk
pick_phone
adb install -r build/game-debug.apk >/dev/null
adb shell monkey -p com.tom.androidgame -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
echo "Installed and launched on phone."
