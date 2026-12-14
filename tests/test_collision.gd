extends "res://tests/test_case.gd"


func _crash() -> void:
	var blocked: int = game._rows.back().lanes[0]
	game._move(blocked - game._lane)
	var frames := 0
	while game._alive and frames < 600:
		step()
		frames += 1


func test_hitting_a_square_kills() -> void:
	_crash()
	check(not game._alive, "ball dies in a blocked lane")


func test_free_lane_survives_long_run_at_top_speed() -> void:
	game._cross_ms = 100
	for i in 3000:
		dodge()
		step()
		if not game._alive:
			break
	check(game._alive, "perfect bot survives at 100 ms crossing")
	check(game._score > 100, "scored while surviving (score %d)" % game._score)


func test_no_tunnelling_on_slow_frames() -> void:
	# Big frame steps (the 0.05 s clamp) must still register the hit.
	game._cross_ms = 100
	var blocked: int = game._rows.back().lanes[0]
	game._move(blocked - game._lane)
	for i in 60:
		step(1, 0.05)
	check(not game._alive, "fast row cannot skip over the ball")


func test_explosion_then_game_over_then_restart() -> void:
	_crash()
	check(game._pieces.size() > 0, "explosion fragments spawned")
	check(not game._game_over.visible, "panel hidden right after crash")
	step(int(game.GAME_OVER_DELAY / DT) + 2)
	check(game._game_over.visible, "panel shown after delay")
	game._restart()
	check(game._alive, "alive after restart")
	check_eq(game._score, 0, "score reset")
	check_eq(game._lane, 1, "lane reset")
	check(game._pieces.is_empty(), "fragments cleared")
	check_eq(game._rows.size(), 1, "one fresh row")
