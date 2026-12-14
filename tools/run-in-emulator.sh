#!/usr/bin/env bash
# Build the x86_64 APK and install+launch it in the Android emulator (AVD "RedBall").
# Starts the emulator window if it isn't running.
#   --if-running   only update an emulator that is already open; never start one
#   --headless     start without a window (automated checks)
set -euo pipefail
cd "$(dirname "$0")/.."
source tools/phone-env.sh
if_running=false; window_flag=()
for a in "$@"; do
	case $a in
		--if-running) if_running=true ;;
		--headless) window_flag=(-no-window -no-audio) ;;
	esac
done

serial=$(emulator_serial)
if [ -z "$serial" ]; then
	if $if_running; then echo "Emulator not running; skipped."; exit 0; fi
	echo "Starting emulator..."
	setsid "$ANDROID_HOME/emulator/emulator" -avd RedBall -no-boot-anim -gpu auto \
		"${window_flag[@]}" >/tmp/redball-emulator.log 2>&1 < /dev/null &
	for _ in $(seq 1 120); do
		serial=$(emulator_serial)
		[ -n "$serial" ] && [ "$(adb -s "$serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = "1" ] && break
		sleep 2
	done
	[ -n "$serial" ] || { echo "Emulator failed to boot; see /tmp/redball-emulator.log"; exit 1; }
fi
export ANDROID_SERIAL=$serial
tools/build-apk.sh "Android Emulator" build/game-emulator.apk
adb install -r build/game-emulator.apk >/dev/null
adb shell am force-stop com.tom.androidgame
adb shell monkey -p com.tom.androidgame -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
echo "Installed and launched in emulator ($serial)."
