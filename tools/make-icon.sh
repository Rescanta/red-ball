#!/usr/bin/env bash
# Regenerate the launcher icons (assets/icon/*.png) from the game's own drawing code,
# on an invisible Xvfb display.
set -euo pipefail
cd "$(dirname "$0")/.."
env -u WAYLAND_DISPLAY xvfb-run -a -s "-screen 0 1280x1024x24" \
	godot --path . --display-driver x11 --rendering-driver opengl3 --script res://tools/make_icon.gd
