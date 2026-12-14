#!/usr/bin/env bash
# Render game frames to PNGs on an invisible virtual display (Xvfb), so no game
# window ever pops up on the desktop. For visual checks / screenshots.
#
# Usage: tools/render-frames.sh OUT_DIR FRAMES [godot args...]
#   tools/render-frames.sh /tmp/frames 60 res://scenes/game.tscn
#   tools/render-frames.sh /tmp/frames 300 --script /path/to/bot.gd
# Frames land in OUT_DIR/f00000000.png ... (30 fps, 405x720 window).
set -euo pipefail
cd "$(dirname "$0")/.."
out=$1; frames=$2; shift 2
mkdir -p "$out"
# Drop the Wayland session so Godot can only see the virtual X display.
env -u WAYLAND_DISPLAY xvfb-run -a -s "-screen 0 1280x1024x24" \
	godot --path . --display-driver x11 --rendering-driver opengl3 \
	--fixed-fps 30 --write-movie "$out/f.png" --quit-after "$frames" "$@"
