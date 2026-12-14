extends Control
## Settings screen: ball / square / background color (each unlocked by the best score),
## vibration, menu and game music picked from the phone, debug overlay.

const MENU_SCENE := "res://scenes/menu.tscn"
const COLOR_TITLES := {"ball": "Ball color", "square": "Square color", "bg": "Background color"}
const MUSIC_TITLES := {"menu": "Menu music", "game": "Game music"}

var _editing := ""  # color key shown in the palette, "" when closed

@onready var _vbox: VBoxContainer = $Scroll/Margin/VBox
@onready var _palette: Control = $Palette
@onready var _grid: Control = $Palette/VBox/Grid
@onready var _color_buttons := {
	"ball": $Scroll/Margin/VBox/BallColor,
	"square": $Scroll/Margin/VBox/SquareColor,
	"bg": $Scroll/Margin/VBox/BgColor,
}


func _ready() -> void:
	for key in _color_buttons:
		_color_buttons[key].pressed.connect(open_palette.bind(key))
	$Scroll/Margin/VBox/Vibration.pressed.connect(_toggle_vibration)
	$Scroll/Margin/VBox/Debug.pressed.connect(_toggle_debug)
	for slot in MUSIC_TITLES:
		_music_row(slot).get_node("Pick").pressed.connect(_pick_music.bind(slot))
		_music_row(slot).get_node("Clear").pressed.connect(_clear_music.bind(slot))
	$Scroll/Margin/VBox/Back.pressed.connect(_back)
	_grid.color_picked.connect(_on_color_picked)
	$Palette/VBox/Buttons/Default.pressed.connect(_reset_color)
	$Palette/VBox/Buttons/Done.pressed.connect(close_palette)
	refresh()
	Music.play_menu()
	$Scroll/Margin/VBox/Back.grab_focus()


func _music_row(slot: String) -> HBoxContainer:
	return _vbox.get_node(slot.capitalize() + "Music")


## Updates every button's text from the current settings.
func refresh() -> void:
	for key in _color_buttons:
		var b: Button = _color_buttons[key]
		var unlocked := Settings.is_unlocked(key)
		b.disabled = not unlocked
		if unlocked:
			b.text = COLOR_TITLES[key]
			b.icon = _swatch(Settings.chosen_color(key))
		else:
			b.text = "%s · unlocks at %d" % [COLOR_TITLES[key], Settings.UNLOCKS[key]]
			b.icon = null
	$Scroll/Margin/VBox/Vibration.text = "Vibration: %s" % ("On" if Settings.vibration else "Off")
	$Scroll/Margin/VBox/Debug.text = (
		"Debug overlay: %s" % ("On" if Settings.debug_overlay else "Off")
	)
	for slot in MUSIC_TITLES:
		var name := Settings.music_name(slot)
		var row := _music_row(slot)
		row.get_node("Pick").text = "%s: %s" % [MUSIC_TITLES[slot], name if name != "" else "none"]
		row.get_node("Clear").disabled = name == ""
	Settings.apply_text_color(self)


static func _swatch(c: Color) -> ImageTexture:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	img.fill_rect(Rect2i(4, 4, S - 8, S - 8), c)
	return ImageTexture.create_from_image(img)


# --- Colors ------------------------------------------------------------------


func open_palette(key: String) -> void:
	_editing = key
	$Palette/VBox/Title.text = COLOR_TITLES[key]
	_grid.selected = Settings.chosen_color(key)
	_palette.visible = true
	$Palette/VBox/Buttons/Done.grab_focus()


func close_palette() -> void:
	_palette.visible = false
	if _editing != "":
		_color_buttons[_editing].grab_focus()
	_editing = ""
	refresh()


func _on_color_picked(c: Color) -> void:
	Settings.set_color(_editing, c)
	_apply_background()


func _reset_color() -> void:
	var c: Color = Settings.COLOR_KEYS[_editing]
	Settings.set_color(_editing, c)
	_grid.selected = c
	_apply_background()


## Background changes show at once on this screen's snow.
func _apply_background() -> void:
	if _editing == "bg":
		$Ground.material.set_shader_parameter("base_color", Settings.color("bg"))
		Settings.apply_text_color(self)


# --- Toggles -----------------------------------------------------------------


func _toggle_vibration() -> void:
	Settings.vibration = not Settings.vibration
	Settings.save()
	if Settings.vibration:
		Input.vibrate_handheld(80)
	refresh()


func _toggle_debug() -> void:
	Settings.debug_overlay = not Settings.debug_overlay
	Settings.save()
	refresh()


# --- Music -------------------------------------------------------------------


func _pick_music(slot: String) -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		_status("Choosing files is not available on this device")
		return
	# Android turns each filter into a MIME type; desktops take "*.ext" patterns.
	var filters := PackedStringArray(["audio/*"])
	if OS.get_name() != "Android":
		filters = PackedStringArray(["*.mp3, *.ogg, *.wav ; Music"])
	DisplayServer.file_dialog_show(
		"Choose " + MUSIC_TITLES[slot].to_lower(),
		"",
		"",
		false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		filters,
		func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
			_on_music_picked.call_deferred(slot, ok, paths)
	)


func _on_music_picked(slot: String, ok: bool, paths: PackedStringArray) -> void:
	if not ok or paths.is_empty():
		return
	_status("Loading…")
	var err := Settings.set_music(slot, paths[0])
	_status(err)
	if err == "" and slot == "menu":
		Music.stop()
		Music.play_menu()
	refresh()


func _clear_music(slot: String) -> void:
	Settings.clear_music(slot)
	if slot == "menu":
		Music.stop()
	_status("")
	refresh()


func _status(text: String) -> void:
	$Scroll/Margin/VBox/Status.text = text


# --- Navigation --------------------------------------------------------------


func _back() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if _palette.visible:
			close_palette()
		else:
			_back()
