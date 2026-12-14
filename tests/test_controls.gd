extends "res://tests/test_case.gd"


func test_starts_in_middle_lane() -> void:
	check_eq(game._lane, 1, "start lane")


func test_one_lane_per_touch_by_screen_half() -> void:
	var w: float = game._view.x
	touch(w * 0.1)
	check_eq(game._lane, 0, "left half from middle")
	touch(w * 0.1)
	check_eq(game._lane, 0, "left half in left lane stays (clamped)")
	touch(w * 0.9)
	check_eq(game._lane, 1, "right half moves only one lane")
	touch(w * 0.9)
	check_eq(game._lane, 2, "right half again")
	touch(w * 0.9)
	check_eq(game._lane, 2, "clamped at right lane")


func test_no_jump_to_middle_from_edge_lanes() -> void:
	# Regression: touches inside an edge lane but on the inner side of the ball's
	# center used to move the ball into the middle lane.
	var lw: float = game._lane_w
	var w: float = game._view.x
	touch(0)
	touch(lw * 0.9)
	check_eq(game._lane, 0, "touch inside left lane, right of ball")
	touch(w)
	touch(w)
	touch(w - lw * 0.9)
	check_eq(game._lane, 2, "touch inside right lane, left of ball")


func test_lane_switch_is_instant() -> void:
	touch(0)
	check_eq(game._ball_x, game._lane_center(0), "ball teleports without stepping")


func test_release_does_not_move() -> void:
	var e := InputEventScreenTouch.new()
	e.position = Vector2(0, 100)
	e.pressed = false
	game._unhandled_input(e)
	check_eq(game._lane, 1, "release alone")


func test_touch_ignored_while_dead() -> void:
	game._die()
	touch(0)
	check_eq(game._lane, 1, "lane after touch on game-over screen")


func test_keyboard() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_LEFT
	e.pressed = true
	game._unhandled_input(e)
	check_eq(game._lane, 0, "left arrow")
