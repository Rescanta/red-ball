extends "res://tests/test_case.gd"

const Game := preload("res://scripts/game.gd")


func _cross_after(points: int) -> int:
	var ms := Game.START_CROSS_MS
	for i in points:
		ms = Game._next_cross_ms(ms)
	return ms


func test_schedule_milestones() -> void:
	check_eq(_cross_after(0), 3000, "start")
	check_eq(_cross_after(1), 2900, "after 1 point")
	check_eq(_cross_after(20), 1000, "after 20 points (100 ms steps)")
	check_eq(_cross_after(21), 975, "after 21 points (25 ms steps)")
	check_eq(_cross_after(40), 500, "after 40 points")
	check_eq(_cross_after(41), 490, "after 41 points (10 ms steps)")
	check_eq(_cross_after(80), 100, "after 80 points (cap)")
	check_eq(_cross_after(500), 100, "stays at cap")


func test_row_crosses_screen_in_cross_ms() -> void:
	for ms in [3000, 1000, 100]:
		game._cross_ms = ms
		var dist: float = game._view.y + game._square
		check_near(dist / game._speed() * 1000.0, ms, 0.5, "crossing time at %d ms" % ms)


func test_score_speeds_up_game() -> void:
	for i in 3:
		while game._score == i and game._alive:
			dodge()
			step()
	check_eq(game._cross_ms, 2700, "after 3 points")
