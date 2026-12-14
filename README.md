# Android Game

Godot 4.7 game, sideloaded to a phone. See `CLAUDE.md` for commands and toolchain.

## Phone setup (one-time)
1. Settings > About phone > tap *Build number* 7 times
2. Settings > System > Developer options > enable *USB debugging*
3. Plug in via USB, accept the "Allow USB debugging?" prompt
4. `adb devices` should list it as `device`
5. `tools/run-on-phone.sh`

## Wireless (no cable)
One-time: Developer options > Wireless debugging > Pair device with pairing code,
then `adb pair <ip:port> <code>`. Afterwards just keep Wireless debugging ON and the
phone on the same Wi-Fi; `tools/run-on-phone.sh` finds it automatically. If it ever
can't, toggle Wireless debugging off/on (it turns off when you switch networks).
