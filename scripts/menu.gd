extends Control
## Main menu: New Game, Continue (disabled), Settings (disabled), Exit.

const GAME_SCENE := "res://scenes/game.tscn"


func _ready() -> void:
	$VBox/NewGame.pressed.connect(_on_new_game)
	$VBox/Exit.pressed.connect(_quit)
	$VBox/NewGame.grab_focus()
	$Build.text = build_label()


## "a1b2c3d · 12-14 16:42" (commit, build time); "+" marks uncommitted changes.
static func build_label() -> String:
	const PATH := "res://build_info.gd"
	if not ResourceLoader.exists(PATH):
		return "dev build"
	var info: GDScript = load(PATH)
	var c: Dictionary = info.get_script_constant_map()
	return "%s%s · %s" % [c.COMMIT, "+" if c.DIRTY else "", c.BUILT]


func _on_new_game() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


func _quit() -> void:
	get_tree().quit()


func _notification(what: int) -> void:
	# Android back button on the menu closes the game.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_quit()
