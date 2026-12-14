extends "res://tests/test_case.gd"

const MENU_SCENE := preload("res://scenes/menu.tscn")

var settings: Node:
	get:
		return tree.root.get_node("Settings")


func test_seven_title_taps_reveal_cheats() -> void:
	var menu: Control = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	var button: Button = menu.get_node("VBox/Cheats")
	check(not button.visible, "hidden at first")
	for i in 6:
		menu.tap_title(10000 + i * 300)
	check(not button.visible, "6 taps are not enough")
	menu.tap_title(10000 + 6 * 300)
	check(button.visible, "7th tap reveals it")
	check(settings.cheats_found, "remembered")
	var vbox := menu.get_node("VBox")
	check_eq(button.get_index(), vbox.get_node("Settings").get_index() - 1, "right above Settings")
	menu.free()
	menu = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	check(menu.get_node("VBox/Cheats").visible, "still there next time")
	menu.free()


func test_slow_taps_start_over() -> void:
	var menu: Control = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	for i in 6:
		menu.tap_title(10000 + i * 300)
	menu.tap_title(10000 + 5 * 300 + 3000)  # long pause before the 7th
	check(not menu.get_node("VBox/Cheats").visible, "count restarted")
	menu.free()


func test_cheat_codes() -> void:
	check_eq(settings.apply_cheat("nope"), "Unknown code", "unknown")
	settings.apply_cheat(" ghost ")
	check(settings.ghost, "ghost on (case/space-insensitive)")
	settings.apply_cheat("RAINBOW")
	check(settings.is_unlocked("bg"), "rainbow unlocks colors at best 0")
	check_eq(settings.active_cheats(), "Ghost, Rainbow", "active list")
	settings.apply_cheat("best 75")
	check_eq(settings.best, 75, "best set")
	settings.load_save()
	check(settings.ghost and settings.unlock_all, "cheats persist")
	settings.apply_cheat("NOCHEATS")
	check(not settings.ghost and not settings.unlock_all, "all off")
	check_eq(settings.best, 75, "best kept")


func test_ghost_passes_through_and_skips_best() -> void:
	settings.ghost = true
	for i in 600:  # never dodge
		step()
	check(game._alive, "survives cubes")
	check(game._score > 0, "still scores")
	game._die()  # e.g. a ghost run that somehow ends
	check_eq(settings.best, 0, "ghost run not saved as best")


func test_menu_code_entry_updates_continue() -> void:
	var menu: Control = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	check(menu.get_node("VBox/Continue").disabled, "continue off at best 0")
	menu.open_cheats()
	menu.enter_code("best 50")
	check_eq(menu.get_node("CheatPanel/VBox/Message").text, "Best score set to 50", "message")
	check(not menu.get_node("VBox/Continue").disabled, "continue on now")
	check_eq(menu.get_node("VBox/Best").text, "Best: 50", "menu shows best")
	check_eq(menu._max_start, 20, "continue range")
	menu.close_cheats()
	check(not menu.get_node("CheatPanel").visible, "panel closes")
	menu.free()


func test_highscore_cheat() -> void:
	settings.best = 40
	check_eq(settings.apply_cheat("highscoreCheat"), "Best score is now 100", "message")
	check_eq(settings.best, 100, "raised to 100")
	settings.best = 150
	settings.apply_cheat("HIGHSCORECHEAT")
	check_eq(settings.best, 150, "never lowers a higher best")


func test_speedhack_halves_speed() -> void:
	var normal: float = game._speed()
	settings.apply_cheat("speedhack")
	check_near(game._speed(), normal / 2.0, 0.001, "half speed")
	settings.apply_cheat("speedhack")
	check_near(game._speed(), normal, 0.001, "toggles back")


func test_invincibility3_passes_three_hits() -> void:
	settings.apply_cheat("invincibility3")
	game._restart()
	check_eq(game._shields, 3, "3 shields at start")
	check(game.get_node("HUD/Shields").visible, "shown in HUD")
	var guard := 0
	while game._alive and guard < 10000:  # never dodge
		step()
		guard += 1
	check(not game._alive, "4th hit explodes")
	check_eq(game._shields, 0, "all used")
	check(game._score >= 3, "passed at least 3 rows (3 through cubes)")
	game._restart()
	check_eq(game._shields, 3, "refilled for the next run")


func test_nocheats_clears_new_cheats() -> void:
	settings.apply_cheat("speedhack")
	settings.apply_cheat("invincibility3")
	check_eq(settings.active_cheats(), "Speedhack, Invincibility3", "active list")
	settings.apply_cheat("nocheats")
	check(not settings.slow_motion and not settings.shields, "off")


func test_menu_title_is_red() -> void:
	var menu: Control = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	var title: Label = menu.get_node("VBox/Title")
	check_eq(title.get_theme_color("font_color"), settings.DEFAULT_BALL, "red title")
	menu.free()
