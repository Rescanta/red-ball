extends Control
## Main menu: New Game, Continue, Settings, Exit.
## Continue opens a picker to start a run from any score up to (best - 30).
## Tapping the title 7 times in a row reveals "Cheat codes" (kept once found).

const GAME_SCENE := "res://scenes/game.tscn"
const SETTINGS_SCENE := "res://scenes/settings.tscn"
const Game := preload("res://scripts/game.gd")
const TITLE_COLOR := Settings.DEFAULT_BALL  # "RED BALL" is always red
const SECRET_TAPS := 7
const TAP_GAP_MS := 1500  # a longer pause between title taps starts the count over

var _max_start := 0
var _title_taps := 0
var _last_tap_ms := -TAP_GAP_MS

@onready var _picker: Control = $Picker
@onready var _slider: HSlider = $Picker/VBox/Slider
@onready var _cheat_panel: Control = $CheatPanel
@onready var _code: LineEdit = $CheatPanel/VBox/Code


func _ready() -> void:
	$VBox/NewGame.pressed.connect(_on_new_game)
	$VBox/Continue.pressed.connect(_open_picker)
	$VBox/Settings.pressed.connect(_open_settings)
	$VBox/Exit.pressed.connect(_quit)
	$Picker/VBox/Start.pressed.connect(func() -> void: _start_game(int(_slider.value)))
	$Picker/VBox/Back.pressed.connect(_close_picker)
	$Picker/VBox/Steps/Minus10.pressed.connect(_nudge.bind(-10))
	$Picker/VBox/Steps/Minus1.pressed.connect(_nudge.bind(-1))
	$Picker/VBox/Steps/Plus1.pressed.connect(_nudge.bind(1))
	$Picker/VBox/Steps/Plus10.pressed.connect(_nudge.bind(10))
	_slider.value_changed.connect(_show_value)
	$VBox/Title.gui_input.connect(_on_title_input)
	$VBox/Cheats.pressed.connect(open_cheats)
	$CheatPanel/VBox/Apply.pressed.connect(func() -> void: enter_code(_code.text))
	_code.text_submitted.connect(enter_code)
	$CheatPanel/VBox/Back.pressed.connect(close_cheats)
	$VBox/Cheats.visible = Settings.cheats_found

	_refresh_continue()
	$VBox/NewGame.grab_focus()
	$Build.text = build_label()
	Settings.apply_text_color(self)
	$VBox/Title.add_theme_color_override("font_color", TITLE_COLOR)
	Music.play_menu()


## "a1b2c3d · 12-14 16:42" (commit, build time); "+" marks uncommitted changes.
static func build_label() -> String:
	const PATH := "res://build_info.gd"
	if not ResourceLoader.exists(PATH):
		return "dev build"
	var info: GDScript = load(PATH)
	var c: Dictionary = info.get_script_constant_map()
	return "%s%s · %s" % [c.COMMIT, "+" if c.DIRTY else "", c.BUILT]


func _on_new_game() -> void:
	_start_game(0)


func _start_game(score: int) -> void:
	Game.start_score = clampi(score, 0, _max_start)
	get_tree().change_scene_to_file(GAME_SCENE)


func _open_settings() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)


func _open_picker() -> void:
	_slider.value = _max_start  # default: as far as Continue allows
	_show_value(_slider.value)
	_picker.visible = true
	$Picker/VBox/Start.grab_focus()


func _close_picker() -> void:
	_picker.visible = false
	$VBox/Continue.grab_focus()


func _nudge(by: int) -> void:
	_slider.value = clampi(int(_slider.value) + by, 0, _max_start)


func _show_value(value: float) -> void:
	$Picker/VBox/Value.text = str(int(value))


func _on_title_input(event: InputEvent) -> void:
	# Mouse events also arrive emulated from touch on the phone; count only those.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap_title(Time.get_ticks_msec())


func tap_title(now_ms: int) -> void:
	_title_taps = _title_taps + 1 if now_ms - _last_tap_ms <= TAP_GAP_MS else 1
	_last_tap_ms = now_ms
	if _title_taps >= SECRET_TAPS and not Settings.cheats_found:
		Settings.cheats_found = true
		Settings.save()
		$VBox/Cheats.visible = true


func open_cheats() -> void:
	_code.text = ""
	$CheatPanel/VBox/Message.text = ""
	_show_active_cheats()
	_cheat_panel.visible = true
	_code.grab_focus()


func close_cheats() -> void:
	_code.release_focus()
	_cheat_panel.visible = false
	_refresh_continue()
	$VBox/Cheats.grab_focus()


func enter_code(code: String) -> void:
	if code.strip_edges() == "":
		return
	$CheatPanel/VBox/Message.text = Settings.apply_cheat(code)
	_code.text = ""
	_show_active_cheats()
	_refresh_continue()


func _show_active_cheats() -> void:
	var on := Settings.active_cheats()
	$CheatPanel/VBox/Active.text = "Active: " + on if on != "" else ""


func _refresh_continue() -> void:
	_max_start = Game.max_continue_score(Settings.best)
	$VBox/Continue.disabled = _max_start == 0
	$VBox/Best.text = "Best: %d" % Settings.best
	_slider.max_value = _max_start
	$Picker/VBox/Range.text = "0 – %d" % _max_start


func _quit() -> void:
	get_tree().quit()


func _notification(what: int) -> void:
	# Android back button: closes the picker / cheat codes, or the game when on the menu.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _picker.visible:
			_close_picker()
		elif _cheat_panel.visible:
			close_cheats()
		else:
			_quit()
