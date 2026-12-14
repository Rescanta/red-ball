extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")
const MENU_SCENE := preload("res://scenes/menu.tscn")


func test_max_continue_score() -> void:
	check_eq(Game.max_continue_score(41), 11, "best 41")
	check_eq(Game.max_continue_score(30), 0, "best 30")
	check_eq(Game.max_continue_score(5), 0, "best below offset")


func test_cross_ms_for_score() -> void:
	check_eq(Game.cross_ms_for_score(0), 3000, "score 0")
	check_eq(Game.cross_ms_for_score(11), 1900, "score 11")
	check_eq(Game.cross_ms_for_score(40), 500, "score 40")
	check_eq(Game.cross_ms_for_score(10000), 100, "huge score")


func test_run_starts_from_start_score() -> void:
	Game.start_score = 11
	game._restart()
	check_eq(game._score, 11, "score")
	check_eq(game._cross_ms, 1900, "speed matches score 11")
	check_eq(game._score_label.text, "11", "HUD")
	while game._score == 11 and game._alive:
		dodge()
		step()
	check_eq(game._score, 12, "keeps counting from there")
	check_eq(game._cross_ms, 1800, "and keeps speeding up")


func test_play_again_keeps_start_score() -> void:
	Game.start_score = 7
	game._restart()
	game._alive = false
	game._restart()
	check_eq(game._score, 7, "restart from same score")


func test_menu_continue_picker() -> void:
	var menu: Control = MENU_SCENE.instantiate()
	tree.root.add_child(menu)
	# Simulate best = 41 without touching the save file.
	menu._max_start = Game.max_continue_score(41)
	menu._slider.max_value = menu._max_start
	menu._open_picker()
	check(menu._picker.visible, "picker opens")
	check_eq(int(menu._slider.value), 11, "defaults to max")
	menu._nudge(10)
	check_eq(int(menu._slider.value), 11, "cannot exceed best - 30")
	menu._nudge(-10)
	menu._nudge(-1)
	check_eq(int(menu._slider.value), 0, "steps down")
	menu._nudge(-1)
	check_eq(int(menu._slider.value), 0, "not below 0")
	menu._close_picker()
	check(not menu._picker.visible, "picker closes")
	menu.free()
