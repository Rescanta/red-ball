# Android game (Godot 4.7, GDScript)

Personal mobile game, sideloaded to my phone over USB or Wi-Fi (wireless debugging, already paired). Never published to a store.

## Game: "Red Ball"
Subway-Surfers-like endless runner on a white screen. A red ball rolls up the screen
in one of 3 lanes. One row of 2 black squares (side ~= lane width, ball diameter == square side)
slides down, leaving one lane free. When the row passes the ball, a new row spawns at
the top immediately; the passed row keeps sliding off the bottom. Hitting a square makes the ball
explode into fragments, then the game-over panel shows. Speed is score-based: a row crosses the screen in 3000 ms, then
-100 ms per point to 1000, -25 to 500, -10 to 100 ms (cap). No lane markings. Each touch moves the ball one lane toward the touched screen half (left half = left, right half = right), instantly on touch-down. Best score saved to `user://save.cfg`.

## Layout
- `project.godot` – engine config (Mobile renderer, portrait 1080x1920, white clear color, touch input)
- `scenes/menu.tscn` + `scripts/menu.gd` – main menu (New Game, Continue/Settings disabled, Exit)
- `scenes/game.tscn` + `scripts/game.gd` – gameplay (drawn with `_draw`), HUD, game-over overlay
- `ui/theme.tres` – global theme (black rounded buttons, grey disabled, black labels)
- `assets/` – art/audio
- `export_presets.cfg` – Android debug export (arm64 only, no Gradle build)
- `tools/run-on-phone.sh` – export debug APK, `adb install`, launch
- `tools/phone-logs.sh` – follow `godot` logcat output
- `tools/render-frames.sh` – render frames to PNG on an invisible Xvfb display (visual checks)
- `tools/phone-env.sh` – sourced helper: toolchain env + `pick_phone` (USB preferred, else Wi-Fi via mDNS; sets `ANDROID_SERIAL`)

## Commands
- Open editor: `godot --editor --path .`
- Run on desktop: `godot --path .`
- Build + deploy to phone: `tools/run-on-phone.sh`
- Check scripts parse: `godot --headless --path . --import --quit` (look for errors)
- Phone check: `adb devices` (phone may be listed twice: USB serial + `adb-...._adb-tls-connect._tcp` Wi-Fi; always set `ANDROID_SERIAL` or use `pick_phone`)
- Logs: `tools/phone-logs.sh`

## Testing without disturbing the user
- NEVER start a visible Godot window (no plain `godot --path .`, no `--write-movie` on the real display):
  the user sees it pop up on their desktop.
- Logic tests: `godot --headless --path . --script <test.gd>` (a `SceneTree` script).
  Headless viewport is landscape (~1920 wide): use `game._view` / `game._lane_w` for positions.
- Visual checks: `tools/render-frames.sh OUT_DIR FRAMES <scene or --script bot.gd>` then read the PNGs.
- Don't inject `adb shell input` taps without checking the game is in focus first; the user may be using the phone.

## Toolchain (user-local, not system)
- JDK 17 at `~/.local/jdk/17` (system Java is 25 — too new for Android tooling; do not use it)
- Android SDK at `~/Android/Sdk` (platform 35, build-tools 35.0.1), `ANDROID_HOME` set in `~/.bashrc`
- Debug keystore: `~/.local/share/godot-android/debug.keystore`
- Godot editor Android paths are in `~/.config/godot/editor_settings-4.7.tres` (`shutdown_adb_on_exit = false`, else exports kill the Wi-Fi adb connection)

## Conventions
- GDScript, tabs, typed variables/returns where practical; `snake_case` files and funcs, `PascalCase` nodes/classes.
- Touch first: use `InputEventScreenTouch/Drag`, keep tap targets >= 96px at 1080 wide.
- Never commit `.godot/`, APKs, or keystores (see `.gitignore`).
- Keep scenes small and composable; logic in scripts attached to the scene root.
