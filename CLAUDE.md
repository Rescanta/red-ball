# Android game (Godot 4.7, GDScript)

Personal mobile game, sideloaded to my phone over USB or Wi-Fi (wireless debugging, already paired). Never published to a store.
Public repo: https://github.com/Rescanta/red-ball

## Game: "Red Ball"
Subway-Surfers-like endless runner on a white screen. A red ball rolls up the screen
in one of 3 lanes. One row of 2 black squares (side ~= lane width, ball diameter == square side)
slides down, leaving one lane free. When the row passes the ball, a new row spawns at
the top immediately; the passed row keeps sliding off the bottom. Hitting a square makes the ball
explode into fragments, then the game-over panel shows. Speed is score-based: a row crosses the screen in 3000 ms, then
-100 ms per point to 1000, -25 to 500, -10 to 100 ms (cap). No lane markings. Each touch moves the ball one lane toward the touched screen half (left half = left, right half = right), instantly on touch-down. Best score saved to `user://save.cfg`.
Continue (enabled once best > 30) opens a picker (slider, ±1/±10) to start a run from any score
0..best-30, with the speed that score would have; "Play Again" restarts from that same score.
Menu shows a build stamp (commit, `+` if uncommitted, build time) bottom-right.
Optional debug overlay (cross ms / lane / rows / fps): `[settings] debug_overlay=true` in save.cfg (Settings screen will toggle it later).

## Workflow (user's preferences)
1. Make the change; `tools/test.sh` must pass (add/adjust tests in `tests/` for new behavior).
2. Commit (pre-commit hook lints + runs tests), then `git push`.
3. If the emulator is open, update it: `tools/run-in-emulator.sh --if-running` (never start it yourself
   with a window; `--headless` for your own checks, then `adb -s emulator-5554 emu kill`).
4. At the END of a task, push the finished build to the real phone ONCE: `tools/run-on-phone.sh`.
   Don't screenshot/tap the phone otherwise; iterate/inspect in the emulator or Xvfb instead.

## Layout
- `project.godot` – engine config (Mobile renderer, portrait 1080x1920, white clear color, touch input;
  `rendering_method.emulator="gl_compatibility"` because Vulkan can't present in the emulator)
- `scenes/menu.tscn` + `scripts/menu.gd` – main menu (New Game, Continue + start-score picker, Settings disabled, Exit, build stamp)
- `scenes/game.tscn` + `scripts/game.gd` – gameplay (drawn with `_draw`), HUD, game-over overlay
- `ui/theme.tres` – global theme (black rounded buttons, grey disabled, black labels, slider with red-ball grabber)
- `tests/` – headless test suite (`test_*.gd` extend `test_case.gd`; `run_tests.gd` runner). Excluded from export.
- `export_presets.cfg` – "Android" (phone, arm64) and "Android Emulator" (x86_64, feature tag `emulator`)
- `build_info.gd` – generated per build by `tools/stamp-build.sh`, git-ignored
- `.githooks/pre-commit` – gdformat check + gdlint on staged .gd, then tests (`core.hooksPath=.githooks`)
- `tools/build-apk.sh PRESET OUT` – stamp + export (also re-enforces `shutdown_adb_on_exit = false`)
- `tools/run-on-phone.sh` – build phone APK, install, launch on the real phone
- `tools/run-in-emulator.sh [--if-running|--headless]` – build x86_64 APK, start AVD `RedBall` if needed, install, launch
- `tools/test.sh` – run tests headless
- `tools/render-frames.sh` – render frames to PNG on an invisible Xvfb display (visual checks)
- `tools/phone-screenshot.sh OUT.png` – real-phone screenshot, refuses unless the game is in focus (only when asked)
- `tools/phone-logs.sh` – follow `godot` logcat output
- `tools/phone-env.sh` – sourced helper: toolchain env, `pick_phone` (real phone only: USB preferred, else
  Wi-Fi via mDNS; sets `ANDROID_SERIAL`), `emulator_serial`, `game_in_focus`

## Commands
- Tests: `tools/test.sh`; lint/format: `~/.local/bin/gdlint scripts tests`, `~/.local/bin/gdformat scripts tests`
- Check scripts parse: `godot --headless --path . --import --quit`
- Phone check: `adb devices` (phone may be listed twice: USB serial + `adb-...._adb-tls-connect._tcp` Wi-Fi;
  emulator is `emulator-5554`; always set `ANDROID_SERIAL` or use the helpers)

## Testing without disturbing the user
- NEVER start a visible window yourself (no plain `godot --path .`, no `--write-movie` on the real display,
  no windowed emulator): the user sees it pop up on their desktop.
- Logic tests go in `tests/`. Headless viewport is landscape (~1920 wide): use `game._view` / `game._lane_w`.
  Tests drive the game with `step()` (game node has processing disabled).
- Visual checks: `tools/render-frames.sh OUT_DIR FRAMES <scene or --script bot.gd>`, or the headless emulator
  (`adb -s emulator-5554 exec-out screencap -p`).
- Real phone: no taps/screenshots unless the user asks; never without `game_in_focus`.

## Toolchain (user-local, not system)
- JDK 17 at `~/.local/jdk/17` (system Java is 25 — too new for Android tooling; do not use it)
- Android SDK at `~/Android/Sdk` (platform 35, build-tools 35.0.1, emulator, image android-33 google_apis x86_64),
  `ANDROID_HOME` set in `~/.bashrc`. AVD `RedBall` = 1080x2400 @440dpi like the user's Xiaomi (Android 13).
- Debug keystore: `~/.local/share/godot-android/debug.keystore`
- Godot editor Android paths are in `~/.config/godot/editor_settings-4.7.tres` (`shutdown_adb_on_exit = false`, else exports kill the Wi-Fi adb connection)
- gdtoolkit (gdlint/gdformat) in `~/.local/bin`; Xvfb for offscreen rendering

## Conventions
- GDScript, tabs, typed variables/returns where practical; `snake_case` files and funcs, `PascalCase` nodes/classes.
  Format with gdformat (100 cols).
- Touch first: use `InputEventScreenTouch/Drag`, keep tap targets >= 96px at 1080 wide.
- Never commit `.godot/`, APKs, keystores or `build_info.gd` (see `.gitignore`).
- Keep scenes small and composable; logic in scripts attached to the scene root.
