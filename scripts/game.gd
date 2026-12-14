extends Node2D
## Endless 3-lane runner. A red ball rolls "forward" (up the screen) while a row of
## two black squares slides down from the top, leaving one lane free. As soon as a
## row has passed the ball, the next row appears at the top.
##
## Controls: swipe left/right, or tap left/right of the ball. Arrow keys / A, D on desktop.

const LANES := 3
const SQUARE_FILL := 0.84           # square side as a fraction of lane width
# Crossing time = how long a row takes to travel the whole screen (fully above the
# top edge -> fully below the bottom edge). It shrinks with every point scored.
const START_CROSS_MS := 3000
# [faster-than-this threshold (ms), step per point (ms)], applied top to bottom.
const CROSS_STEPS := [[1000, 100], [500, 25], [300, 10]]
const MIN_CROSS_MS := 300
const LANE_SWITCH_SHARPNESS := 18.0 # higher = snappier sideways movement
const HIT_FORGIVENESS := 0.85       # collide when overlap is deeper than this * radius
const SWIPE_MIN := 60.0
const TAP_MAX := 30.0
const SAVE_PATH := "user://save.cfg"
const MENU_SCENE := "res://scenes/menu.tscn"

const COLOR_BALL := Color(0.9, 0.08, 0.08)
const COLOR_BALL_SEAM := Color(0.6, 0.02, 0.02)
const COLOR_SQUARE := Color.BLACK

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
var _roll := 0.0             # ball rotation, radians
var _row_y := 0.0            # top edge of the current obstacle row
var _row_lanes: Array[int] = []
var _score := 0
var _best := 0
var _alive := true

# Touch tracking
var _touch_start := Vector2.ZERO
var _touch_swiped := false

@onready var _score_label: Label = $HUD/Score
@onready var _game_over: Control = $HUD/GameOver


func _ready() -> void:
	_best = _load_best()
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
	_cross_ms = START_CROSS_MS
	_score = 0
	_alive = true
	_score_label.text = "0"
	_game_over.visible = false
	_spawn_row()


func _spawn_row() -> void:
	var free_lane := randi() % LANES
	_row_lanes.clear()
	for i in LANES:
		if i != free_lane:
			_row_lanes.append(i)
	_row_y = -_square


func _lane_center(lane: int) -> float:
	return _lane_w * (lane + 0.5)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # avoid huge jumps after the app resumes
	if _alive:
		var move := _speed() * delta
		_roll += move / _radius
		_ball_x = lerpf(_ball_x, _lane_center(_lane), 1.0 - exp(-LANE_SWITCH_SHARPNESS * delta))

		# Move in small sub-steps so a fast row can never jump over the ball in one frame.
		var steps := maxi(1, ceili(move / (_radius * 0.25)))
		var hit := false
		for i in steps:
			_row_y += move / steps
			if _hits_obstacle():
				hit = true
				break
		if hit:
			_die()
		elif _row_y > _ball_y + _radius:
			_score += 1
			_score_label.text = str(_score)
			_cross_ms = _next_cross_ms(_cross_ms)
			_spawn_row()
	queue_redraw()


## Pixels per second so a row crosses the full screen (plus its own height) in _cross_ms.
func _speed() -> float:
	return (_view.y + _square) / (_cross_ms / 1000.0)


## 3000 -> 1000 in 100 ms steps, -> 500 in 25 ms steps, -> 300 in 10 ms steps, then stays.
static func _next_cross_ms(ms: int) -> int:
	for step in CROSS_STEPS:
		if ms > step[0]:
			return maxi(ms - step[1], step[0])
	return MIN_CROSS_MS


func _hits_obstacle() -> bool:
	var center := Vector2(_ball_x, _ball_y)
	var limit := _radius * HIT_FORGIVENESS
	for lane in _row_lanes:
		var rect := _square_rect(lane)
		var nearest := Vector2(
			clampf(center.x, rect.position.x, rect.end.x),
			clampf(center.y, rect.position.y, rect.end.y))
		if center.distance_to(nearest) < limit:
			return true
	return false


func _square_rect(lane: int) -> Rect2:
	return Rect2(_lane_center(lane) - _square * 0.5, _row_y, _square, _square)


func _die() -> void:
	_alive = false
	Input.vibrate_handheld(200)
	if _score > _best:
		_best = _score
		_save_best()
	$HUD/GameOver/VBox/ScoreLabel.text = "Score: %d" % _score
	$HUD/GameOver/VBox/BestLabel.text = "Best: %d" % _best
	await get_tree().create_timer(0.35).timeout
	_game_over.visible = true
	$HUD/GameOver/VBox/Retry.grab_focus()


func _move(dir: int) -> void:
	if _alive:
		_lane = clampi(_lane + dir, 0, LANES - 1)


# --- Input -------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_start = event.position
			# A touch that began on the game-over screen must not steer the next run.
			_touch_swiped = not _alive
		elif not _touch_swiped and event.position.distance_to(_touch_start) < TAP_MAX:
			_move(-1 if event.position.x < _ball_x else 1)
	elif event is InputEventScreenDrag and not _touch_swiped:
		var d: Vector2 = event.position - _touch_start
		if absf(d.x) > SWIPE_MIN and absf(d.x) > absf(d.y):
			_touch_swiped = true
			_move(signi(int(d.x)))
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
	for lane in _row_lanes:
		draw_rect(_square_rect(lane), COLOR_SQUARE)

	_draw_ball(Vector2(_ball_x, _ball_y))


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
		draw_line(c + Vector2(-half, y), c + Vector2(half, y), COLOR_BALL_SEAM, r * 0.12 * cos(a) + 2.0, true)
	# Simple highlight so it reads as a sphere.
	draw_circle(c + Vector2(-r * 0.35, -r * 0.35), r * 0.22, Color(1, 1, 1, 0.35), true, -1.0, true)
	draw_arc(c, r, 0.0, TAU, 64, Color(0.45, 0.0, 0.0), 4.0, true)


# --- Save --------------------------------------------------------------------

func _load_best() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		return int(cfg.get_value("score", "best", 0))
	return 0


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", _best)
	cfg.save(SAVE_PATH)
