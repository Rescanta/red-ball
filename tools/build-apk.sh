#!/usr/bin/env bash
# Stamp the build and export a debug APK.  Usage: tools/build-apk.sh PRESET OUT.apk
#   PRESET: "Android" (phone, arm64) or "Android Emulator" (x86_64)
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
tools/stamp-build.sh
# Godot kills adb after exporting unless this editor setting is false (that drops the
# Wi-Fi phone connection). It has been reset once already, so enforce it every build.
settings="$HOME/.config/godot/editor_settings-4.7.tres"
if [ -f "$settings" ] && ! grep -q '^export/android/shutdown_adb_on_exit = false' "$settings"; then
	sed -i '/^export\/android\/shutdown_adb_on_exit/d; /^\[resource\]/a export/android/shutdown_adb_on_exit = false' "$settings"
fi
mkdir -p "$(dirname "$2")"
godot --headless --path . --export-debug "$1" "$2" >/dev/null 2>&1 || {
	echo "Export failed; rerun for details: godot --headless --path . --export-debug \"$1\" \"$2\""
	exit 1
}
echo "Built $2 [$(sed -n 's/^const COMMIT := "\(.*\)"/\1/p' build_info.gd)]"
