# Android game (Godot 4.7, GDScript)

Personal mobile game, sideloaded to my phone over USB. Never published to a store.

## Layout
- `project.godot` – engine config (Mobile renderer, portrait 1080x1920, touch input)
- `scenes/` – `.tscn` scenes; `scripts/` – GDScript; `assets/` – art/audio
- `export_presets.cfg` – Android debug export (arm64 only, no Gradle build)
- `tools/run-on-phone.sh` – export debug APK, `adb install`, launch

## Commands
- Open editor: `godot --editor --path .`
- Run on desktop: `godot --path .`
- Build + deploy to phone: `tools/run-on-phone.sh`
- Check scripts parse: `godot --headless --path . --import --quit` (look for errors)
- Phone check: `adb devices`; logs: `adb logcat -s godot`

## Toolchain (user-local, not system)
- JDK 17 at `~/.local/jdk/17` (system Java is 25 — too new for Android tooling; do not use it)
- Android SDK at `~/Android/Sdk` (platform 35, build-tools 35.0.1), `ANDROID_HOME` set in `~/.bashrc`
- Debug keystore: `~/.local/share/godot-android/debug.keystore`
- Godot editor Android paths are in `~/.config/godot/editor_settings-4.7.tres`

## Conventions
- GDScript, tabs, typed variables/returns where practical; `snake_case` files and funcs, `PascalCase` nodes/classes.
- Touch first: use `InputEventScreenTouch/Drag`, keep tap targets >= 96px at 1080 wide.
- Never commit `.godot/`, APKs, or keystores (see `.gitignore`).
- Keep scenes small and composable; logic in scripts attached to the scene root.
