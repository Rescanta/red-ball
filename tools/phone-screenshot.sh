#!/usr/bin/env bash
# Screenshot the REAL phone, but only if the game is the app in front.
# Use sparingly (user prefers minimal phone interaction); prefer the emulator.
#   tools/phone-screenshot.sh OUT.png
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
pick_phone >/dev/null
game_in_focus || { echo "Game is not open on the phone; not taking a screenshot."; exit 2; }
adb exec-out screencap -p > "$1"
echo "Saved $1"
