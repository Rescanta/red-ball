#!/usr/bin/env bash
# Build a debug APK and install+launch it on the USB-connected phone.
set -euo pipefail
cd "$(dirname "$0")/.."
export JAVA_HOME="$HOME/.local/jdk/17" ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/platform-tools:$PATH"
adb get-state >/dev/null 2>&1 || { echo "No phone found. Run 'adb devices' (USB debugging on? authorized?)"; exit 1; }
mkdir -p build
godot --headless --path . --export-debug "Android" build/game-debug.apk
adb install -r build/game-debug.apk
adb shell monkey -p com.tom.androidgame -c android.intent.category.LAUNCHER 1 >/dev/null
echo "Launched."
