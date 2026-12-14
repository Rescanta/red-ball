extends "res://tests/test_case.gd"


func _phase_at(score: int) -> float:
	game._score = score
	game._rows.clear()
	game._spawn_row()
	game._update_light()
	return game.cycle_phase()


func test_sun_is_up_at_start() -> void:
	_phase_at(0)
	check(game._sunlight > 0.5, "daylight at score 0 (got %.2f)" % game._sunlight)


func test_night_comes_and_cycle_repeats_every_100() -> void:
	var night := false
	for s in 100:
		_phase_at(s)
		if game._sunlight == 0.0:
			night = true
	check(night, "there is a night in each 100 points")
	for s in [0, 30, 77]:
		check_near(
			_phase_at(s), _phase_at(s + 100), 0.0001, "same light at %d and %d" % [s, s + 100]
		)


func test_sun_moves_right_to_left() -> void:
	_phase_at(5)
	var early: float = game._sun_pos.x
	_phase_at(50)
	check(game._sun_pos.x < early, "sun further left later in the day")


func test_ball_leaves_a_track() -> void:
	step(30)
	var seg: PackedVector2Array = game._trail.back()
	check(seg.size() >= 3, "track points recorded")
	var lanes_before: int = game._trail.size()
	game._move(1)
	check_eq(game._trail.size(), lanes_before + 1, "lane jump starts a new track segment")
	game._move(1)  # already at the edge: no new segment
	check_eq(game._trail.size(), lanes_before + 1, "no segment without a move")


func test_explosion_has_sound() -> void:
	var boom: AudioStreamPlayer = game.get_node("Boom")
	check(boom.stream != null and boom.stream.get_length() > 0.3, "explosion sound loaded")


func test_vibration_setting_is_respected() -> void:
	tree.root.get_node("Settings").vibration = false
	game._die()  # must not fail without vibration
	check(not game._alive, "died")
