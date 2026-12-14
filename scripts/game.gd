extends Node2D
## Endless 3-lane runner. A red ball rolls "forward" (up the screen) while a row of
## two black squares slides down from the top, leaving one lane free. As soon as a
## row has passed the ball, the next row appears at the top; the passed row keeps
## sliding down until it leaves the screen. Hitting a square makes the ball explode.
##
## Controls: each touch moves the ball one lane toward the half of the screen you touched
## (left half = left, right half = right), instantly on touch-down. Arrow keys / A, D on desktop.

const LANES := 3
const SQUARE_FILL := 0.84  # square side as a fraction of lane width
# Crossing time = how long a row takes to travel the whole screen (fully above the
# top edge -> fully below the bottom edge). It shrinks with every point scored.
const START_CROSS_MS := 3000
# [faster-than-this threshold (ms), step per point (ms)], applied top to bottom.
const CROSS_STEPS := [[1000, 100], [500, 25], [100, 10]]
const MIN_CROSS_MS := 100
const HIT_FORGIVENESS := 0.85  # collide when overlap is deeper than this * radius
const SAVE_PATH := "user://save.cfg"
const MENU_SCENE := "res://scenes/menu.tscn"
# Continue may start a run from any score up to (best - CONTINUE_BEHIND).
const CONTINUE_BEHIND := 30

const COLOR_BALL := Color(0.9, 0.08, 0.08)
const COLOR_BALL_SEAM := Color(0.6, 0.02, 0.02)
const COLOR_SQUARE := Color.BLACK

const EXPLOSION_PIECES := 36
const EXPLOSION_TIME := 0.8  # seconds the fragments live
const GAME_OVER_DELAY := 0.9  # seconds from crash to the game-over panel

## Score the next run starts from (set by the menu's Continue picker; New Game sets 0).
## "Play Again" restarts from the same score.
static var start_score := 0

# Layout (recomputed when the screen size changes)
var _view := Vector2.ZERO
var _lane_w := 0.0
var _square := 0.0
var _radius := 0.0
var _ball_y := 0.0

# State
var _lane := 1
var _ball_x := 0.0
var _cross_ms := START_CROSS_MS
var _roll := 0.0  # ball rotation, radians
# Obstacle rows: {"y": top edge, "lanes": Array[int], "passed": bool}. The last row is
# the one still coming at the ball; passed rows slide off the bottom and are dropped.
var _rows: Array[Dictionary] = []
var _score := 0
var _best := 0
var _alive := true
var _dead_time := 0.0  # seconds since the crash
# Explosion fragments: {"p": Vector2, "v": Vector2, "r": float, "c": Color}
var _pieces: Array[Dictionary] = []
# Small text with speed / lane / FPS in the corner. Stored in save.cfg
# ([settings] debug_overlay); the Settings screen will toggle it later.
var _debug_overlay := false

@onready var _score_label: Label = $HUD/Score
@onready var _game_over: Control = $HUD/GameOver


func _ready() -> void:
	_best = load_best()
	_debug_overlay = _load_setting("debug_overlay", false)
	$HUD/GameOver/VBox/Retry.pressed.connect(_restart)
	$HUD/GameOver/VBox/Menu.pressed.connect(_to_menu)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_restart()


func _layout() -> void:
	_view = get_viewport_rect().size
	_lane_w = _view.x / LANES
	_square = _lane_w * SQUARE_FILL
	_radius = _square * 0.5  # ball diameter == square side
	_ball_y = _view.y - _lane_w * 1.25
	_ball_x = _lane_center(_lane)


func _restart() -> void:
	_lane = 1
	_ball_x = _lane_center(_lane)
	_score = start_score
	_cross_ms = cross_ms_for_score(_score)
	_alive = true
	_pieces.clear()
	_rows.clear()
	_score_label.text = str(_score)
	_game_over.visible = false
	_spawn_row()


func _spawn_row() -> void:
	var free_lane := randi() % LANES
	var lanes: Array[int] = []
	for i in LANES:
		if i != free_lane:
			lanes.append(i)
	_rows.append({"y": -_square, "lanes": lanes, "passed": false})


func _lane_center(lane: int) -> float:
	return _lane_w * (lane + 0.5)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # avoid huge jumps after the app resumes
	if _alive:
		_update_rows(delta)
	else:
		_update_explosion(delta)
	queue_redraw()


func _update_rows(delta: float) -> void:
	var move := _speed() * delta
	_roll += move / _radius

	# Move in small sub-steps so a fast row can never jump over the ball in one frame.
	var steps := maxi(1, ceili(move / (_radius * 0.25)))
	for i in steps:
		for row in _rows:
			row.y += move / steps
		if _hits_obstacle():
			_die()
			return

	var current: Dictionary = _rows.back()
	if not current.passed and current.y > _ball_y + _radius:
		current.passed = true
		_score += 1
		_score_label.text = str(_score)
		_cross_ms = _next_cross_ms(_cross_ms)
		_spawn_row()

	# Drop rows that have fully left the bottom of the screen.
	_rows = _rows.filter(func(r: Dictionary) -> bool: return r.y < _view.y)


## Pixels per second so a row crosses the full screen (plus its own height) in _cross_ms.
func _speed() -> float:
	return (_view.y + _square) / (_cross_ms / 1000.0)


## 3000 -> 1000 in 100 ms steps, -> 500 in 25 ms steps, -> 100 in 10 ms steps, then stays.
static func _next_cross_ms(ms: int) -> int:
	for step in CROSS_STEPS:
		if ms > step[0]:
			return maxi(ms - step[1], step[0])
	return MIN_CROSS_MS


## Crossing time after `score` points, as if they had all been scored from the start.
static func cross_ms_for_score(score: int) -> int:
	var ms := START_CROSS_MS
	for i in score:
		if ms == MIN_CROSS_MS:
			break
		ms = _next_cross_ms(ms)
	return ms


## Highest score Continue can start from (0 = Continue unavailable).
static func max_continue_score(best: int) -> int:
	return maxi(best - CONTINUE_BEHIND, 0)


func _hits_obstacle() -> bool:
	var center := Vector2(_ball_x, _ball_y)
	var limit := _radius * HIT_FORGIVENESS
	for row in _rows:
		for lane in row.lanes:
			var rect := _square_rect(lane, row.y)
			var nearest := Vector2(
				clampf(center.x, rect.position.x, rect.end.x),
				clampf(center.y, rect.position.y, rect.end.y)
			)
			if center.distance_to(nearest) < limit:
				return true
	return false


func _square_rect(lane: int, top: float) -> Rect2:
	return Rect2(_lane_center(lane) - _square * 0.5, top, _square, _square)


func _die() -> void:
	_alive = false
	_dead_time = 0.0
	Input.vibrate_handheld(250)
	_explode()
	if _score > _best:
		_best = _score
		_save_best()
	$HUD/GameOver/VBox/ScoreLabel.text = "Score: %d" % _score
	$HUD/GameOver/VBox/BestLabel.text = "Best: %d" % _best


func _explode() -> void:
	_pieces.clear()
	var c := Vector2(_ball_x, _ball_y)
	for i in EXPLOSION_PIECES:
		var dir := Vector2.from_angle(randf() * TAU)
		var spd := _radius * randf_range(2.5, 9.0)
		(
			_pieces
			. append(
				{
					"p": c + dir * _radius * randf() * 0.6,
					"v": dir * spd,
					"r": _radius * randf_range(0.07, 0.22),
					"c": COLOR_BALL.darkened(randf() * 0.45),
				}
			)
		)


func _update_explosion(delta: float) -> void:
	_dead_time += delta
	for piece in _pieces:
		piece.p += piece.v * delta
		piece.v *= exp(-3.0 * delta)  # air drag
	if _dead_time >= GAME_OVER_DELAY and not _game_over.visible:
		_game_over.visible = true
		$HUD/GameOver/VBox/Retry.grab_focus()


func _move(dir: int) -> void:
	_go_to_lane(_lane + dir)


func _go_to_lane(lane: int) -> void:
	if _alive:
		_lane = clampi(lane, 0, LANES - 1)
		_ball_x = _lane_center(_lane)  # instant: the ball teleports to the new lane


# --- Input -------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		# One lane per touch: left half of the screen = left, right half = right.
		# (Comparing with the ball's x instead made a touch slightly right of a ball in
		# the left lane jump it to the middle.)
		_move(-1 if event.position.x < _view.x * 0.5 else 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				_move(-1)
			KEY_RIGHT, KEY_D:
				_move(1)
			KEY_ESCAPE:
				_to_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_to_menu()


func _to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE)


# --- Drawing -----------------------------------------------------------------


func _draw() -> void:
	for row in _rows:
		for lane in row.lanes:
			draw_rect(_square_rect(lane, row.y), COLOR_SQUARE)

	if _alive:
		_draw_ball(Vector2(_ball_x, _ball_y))
	else:
		_draw_explosion()

	if _debug_overlay:
		var text := (
			"cross %d ms  lane %d  rows %d  %d fps"
			% [_cross_ms, _lane, _rows.size(), Engine.get_frames_per_second()]
		)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(24, _view.y - 30),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			34,
			Color(0.5, 0.5, 0.5)
		)


func _draw_explosion() -> void:
	var t := clampf(_dead_time / EXPLOSION_TIME, 0.0, 1.0)
	# Expanding shock ring that fades out quickly.
	if t < 0.4:
		var k := t / 0.4
		var ring := COLOR_BALL
		ring.a = 1.0 - k
		draw_arc(
			Vector2(_ball_x, _ball_y),
			_radius * (0.8 + 1.6 * k),
			0.0,
			TAU,
			64,
			ring,
			_radius * 0.12 * (1.0 - k) + 2.0,
			true
		)
	for piece in _pieces:
		var col: Color = piece.c
		col.a = 1.0 - t
		draw_circle(piece.p, piece.r * (1.0 - 0.5 * t), col, true, -1.0, true)


func _draw_ball(c: Vector2) -> void:
	var r := _radius
	draw_circle(c, r, COLOR_BALL, true, -1.0, true)
	# Seams on the visible (upper) hemisphere move up the ball as it rolls forward.
	for k in 3:
		var a := fposmod(_roll + k * TAU / 3.0, TAU)
		if cos(a) <= 0.0:
			continue  # seam is on the hidden side
		var y := -r * sin(a)
		var half := sqrt(maxf(r * r - y * y, 0.0))
		draw_line(
			c + Vector2(-half, y),
			c + Vector2(half, y),
			COLOR_BALL_SEAM,
			r * 0.12 * cos(a) + 2.0,
			true
		)
	draw_arc(c, r, 0.0, TAU, 64, Color(0.45, 0.0, 0.0), 4.0, true)


# --- Save --------------------------------------------------------------------


static func load_best() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		return int(cfg.get_value("score", "best", 0))
	return 0


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)  # keep other sections (settings)
	cfg.set_value("score", "best", _best)
	cfg.save(SAVE_PATH)


func _load_setting(key: String, default: Variant) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		return cfg.get_value("settings", key, default)
	return default
