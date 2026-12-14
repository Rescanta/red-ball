#!/usr/bin/env bash
# Follow the game's log output from the connected phone (USB or Wi-Fi).
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
pick_phone
adb logcat -c
exec adb logcat -s godot
