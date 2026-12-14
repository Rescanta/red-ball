extends "res://tests/test_case.gd"


func test_rows_have_two_squares_and_one_free_lane() -> void:
	for i in 300:
		game._spawn_row()
		var lanes: Array = game._rows.back().lanes
		check_eq(lanes.size(), 2, "squares per row")
		check(lanes[0] != lanes[1], "squares in different lanes")
		check(lanes.all(func(l: int) -> bool: return l >= 0 and l < 3), "lanes in range")


func test_rows_never_repeat_lanes_back_to_back() -> void:
	var free_seen := {}
	for i in 300:
		var prev: Array = game._rows.back().lanes.duplicate()
		game._spawn_row()
		var lanes: Array = game._rows.back().lanes
		lanes.sort()
		prev.sort()
		check(lanes != prev, "row %d repeats the previous lanes" % i)
		free_seen[game._free_lane(game._rows.back())] = true
	check_eq(free_seen.size(), 3, "every lane still gets to be the free one")


func test_new_row_spawns_at_top_when_row_passes_ball() -> void:
	check_eq(game._rows.size(), 1, "one row at start")
	while game._score == 0 and game._alive:
		dodge()
		step()
	check_eq(game._rows.size(), 2, "passed row + new row")
	check(game._rows[0].passed, "old row marked passed")
	check(game._rows[1].y <= -game._square + 1.0, "new row starts above the top edge")


func test_passed_row_slides_off_screen_then_is_removed() -> void:
	while game._score == 0 and game._alive:
		dodge()
		step()
	var old: Dictionary = game._rows[0]
	var y0: float = old.y
	step()
	check(old.y > y0, "passed row keeps moving down")
	var frames := 0
	while game._rows.has(old) and frames < 600:
		dodge()
		step()
		frames += 1
	check(not game._rows.has(old), "passed row removed")
	check(old.y >= game._view.y, "removed only after leaving the bottom edge")
