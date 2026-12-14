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

## Emulator
`tools/run-in-emulator.sh` opens the Android emulator (virtual phone "RedBall", same
screen as the real one) and installs the latest build. The menu's bottom-right corner
shows which build is installed (commit · build time, `+` = uncommitted changes).

## Tests
`tools/test.sh` runs the headless test suite; a pre-commit hook runs it plus
`gdlint`/`gdformat --check` automatically.
