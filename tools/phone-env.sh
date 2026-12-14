#!/usr/bin/env bash
# Source me. Sets up toolchain env and picks ONE connected phone (USB preferred,
# then Wi-Fi / wireless debugging), exporting ANDROID_SERIAL so adb never sees
# "more than one device". Tries to reconnect over Wi-Fi if nothing is attached.
export JAVA_HOME="$HOME/.local/jdk/17" ANDROID_HOME="$HOME/Android/Sdk"
export PATH="$ANDROID_HOME/platform-tools:$PATH"

# Real phones only (the emulator shows up as emulator-NNNN and is never picked).
_list_phones() { adb devices | awk 'NR>1 && $2=="device" && $1 !~ /^emulator-/ {print $1}'; }

# Serial of a running emulator, empty if none.
emulator_serial() { adb devices | awk 'NR>1 && $2=="device" && $1 ~ /^emulator-/ {print $1; exit}'; }

# Fail unless the game is the app currently in front on the phone (don't disturb other apps).
game_in_focus() {
	adb shell dumpsys window 2>/dev/null | grep -q "mCurrentFocus=.*com.tom.androidgame"
}

pick_phone() {
	adb start-server >/dev/null 2>&1
	local phones
	phones=$(_list_phones)
	if [ -z "$phones" ]; then
		# Wireless debugging re-advertises itself over mDNS; connect to whatever is there.
		for ep in $(adb mdns services 2>/dev/null | awk '/_adb-tls-connect/ {print $3}'); do
			adb connect "$ep" >/dev/null 2>&1
		done
		sleep 1
		phones=$(_list_phones)
	fi
	if [ -z "$phones" ]; then
		echo "No phone found."
		echo " - USB: plug in, USB debugging on, accept the prompt"
		echo " - Wi-Fi: same network, Developer options > Wireless debugging ON"
		return 1
	fi
	# USB serials have no ':' and no '._adb-tls' suffix.
	ANDROID_SERIAL=$(echo "$phones" | grep -v -e ':' -e '_adb-tls' | head -1 || true)
	[ -n "$ANDROID_SERIAL" ] || ANDROID_SERIAL=$(echo "$phones" | head -1)
	export ANDROID_SERIAL
	echo "Using phone: $ANDROID_SERIAL"
}
