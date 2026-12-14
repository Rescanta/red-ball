extends Control
## Main menu: New Game, Continue, Settings, Exit.
## Continue opens a picker to start a run from any score up to (best - 30).

const GAME_SCENE := "res://scenes/game.tscn"
const SETTINGS_SCENE := "res://scenes/settings.tscn"
const Game := preload("res://scripts/game.gd")

var _max_start := 0

@onready var _picker: Control = $Picker
@onready var _slider: HSlider = $Picker/VBox/Slider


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

	_max_start = Game.max_continue_score(Settings.best)
	$VBox/Continue.disabled = _max_start == 0
	_slider.max_value = _max_start
	$Picker/VBox/Range.text = "0 – %d" % _max_start
	$VBox/NewGame.grab_focus()
	$Build.text = build_label()
	Settings.apply_text_color(self)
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


func _quit() -> void:
	get_tree().quit()


func _notification(what: int) -> void:
	# Android back button: closes the picker, or the game when on the menu.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _picker.visible:
			_close_picker()
		else:
			_quit()
