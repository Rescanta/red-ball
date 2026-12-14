extends Node2D
## Endless 3-lane runner on snow. A ball rolls "forward" (up the screen) leaving a track in
## the snow, while a row of two jelly cubes slides down from the top, leaving one lane free.
## As soon as a row has passed the ball, the next row appears at the top; the passed row keeps
## sliding down until it leaves the screen. Hitting a cube makes the ball explode.
## A sun crosses the sky from right to left every 100 points, followed by a short night.
##
## Controls: each touch moves the ball one lane toward the half of the screen you touched
## (left half = left, right half = right), instantly on touch-down. Arrow keys / A, D on desktop.

const Sfx := preload("res://scripts/sfx.gd")

const LANES := 3
const SQUARE_FILL := 0.84  # square side as a fraction of lane width
# Crossing time = how long a row takes to travel the whole screen (fully above the
# top edge -> fully below the bottom edge). It shrinks with every point scored.
const START_CROSS_MS := 3000
# [faster-than-this threshold (ms), step per point (ms)], applied top to bottom.
const CROSS_STEPS := [[1000, 100], [500, 25], [100, 10]]
const MIN_CROSS_MS := 100
const HIT_FORGIVENESS := 0.85  # collide when overlap is deeper than this * radius
const MENU_SCENE := "res://scenes/menu.tscn"
# Continue may start a run from any score up to (best - CONTINUE_BEHIND).
const CONTINUE_BEHIND := 30

# Day/night: one cycle per CYCLE_POINTS points; the sun is up for the first DAY_PART of it.
const CYCLE_POINTS := 100
const DAY_PART := 0.75
const CYCLE_OFFSET := 8  # points: at score 0 the sun has just risen
const NIGHT_LIGHT := Color(0.42, 0.47, 0.66)  # darker, bluish, still clearly visible
const DUSK_TINT := Color(1.0, 0.8, 0.62)

# Jelly cubes: height as a fraction of the side; sideways wobble.
const CUBE_HEIGHT := 0.45
const WOBBLE_AMOUNT := 0.1  # top face sway, fraction of the side
const WOBBLE_HZ := 1.1
const TILE := 720.0  # snow texture tile in px (see snow.gdshader)
const TRAIL_STEP := 10.0  # px between recorded track points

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
# Obstacle rows: {"y": top edge, "lanes": Array[int], "passed": bool, "seed": float}. The last
# row is the one still coming at the ball; passed rows slide off the bottom and are dropped.
var _rows: Array[Dictionary] = []
var _score := 0
var _best := 0
var _alive := true
var _dead_time := 0.0  # seconds since the crash
var _time := 0.0  # seconds, drives wobble and sparkles
var _dist := 0.0  # px the ball has rolled this run
# Track in the snow: segments (a new one after each lane jump) of points [x, _dist when made].
var _trail: Array[PackedVector2Array] = []
# Explosion fragments: {"p": Vector2, "v": Vector2, "r": float, "c": Color}
var _pieces: Array[Dictionary] = []
var _debug_overlay := false
var _shields := 0  # INVINCIBILITY3 cheat: collisions left to pass through this run

# Colors (from Settings)
var _ball_color := Settings.DEFAULT_BALL
var _cube_color := Settings.DEFAULT_SQUARE
var _bg_color := Settings.DEFAULT_BG

# Lighting, updated every frame by _update_light()
var _sunlight := 1.0  # 0 at night
var _sun_height := 0.5  # 0 at the horizon, 1 overhead
var _sun_pos := Vector2.ZERO  # where the sun glows, above the top edge
var _to_sun := Vector2.UP  # screen direction toward the sun

@onready var _score_label: Label = $HUD/Score
@onready var _game_over: Control = $HUD/GameOver
@onready var _ground: ColorRect = $Ground
@onready var _daylight: CanvasModulate = $Daylight


func _ready() -> void:
	_best = Settings.best
	_debug_overlay = Settings.debug_overlay
	_ball_color = Settings.color("ball")
	_cube_color = Settings.color("square")
	_bg_color = Settings.color("bg")
	_ground.material.set_shader_parameter("base_color", _bg_color)
	var text := Settings.text_color()
	_score_label.add_theme_color_override("font_color", text)
	$HUD/Shields.add_theme_color_override("font_color", text)
	for label in $HUD/GameOver/VBox.get_children():
		if label is Label:
			label.add_theme_color_override("font_color", text)
	var dim := _bg_color
	dim.a = 0.8
	$HUD/GameOver/Dim.color = dim
	$Boom.stream = Sfx.explosion()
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
	_ground.size = _view
	_ground.material.set_shader_parameter("size", _view)


func _restart() -> void:
	_lane = 1
	_ball_x = _lane_center(_lane)
	_score = start_score
	_cross_ms = cross_ms_for_score(_score)
	_alive = true
	_dist = 0.0
	_trail = [PackedVector2Array([Vector2(_ball_x, 0.0)])]
	_pieces.clear()
	_rows.clear()
	_score_label.text = str(_score)
	_shields = Settings.SHIELDS if Settings.shields else 0
	_show_shields()
	_game_over.visible = false
	_spawn_row()
	_update_light()
	Music.play_game()  # the game song starts anew every run


## The new row never repeats the previous row's lanes (its free lane moves every time).
func _spawn_row() -> void:
	var free_lane := randi() % LANES
	if not _rows.is_empty():
		var last_free: int = _free_lane(_rows.back())
		free_lane = (last_free + 1 + randi() % (LANES - 1)) % LANES
	var lanes: Array[int] = []
	for i in LANES:
		if i != free_lane:
			lanes.append(i)
	_rows.append({"y": -_square, "lanes": lanes, "passed": false, "seed": randf() * TAU})


static func _free_lane(row: Dictionary) -> int:
	for lane in LANES:
		if not lane in row.lanes:
			return lane
	return -1


func _lane_center(lane: int) -> float:
	return _lane_w * (lane + 0.5)


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)  # avoid huge jumps after the app resumes
	_time += delta
	if _alive:
		_update_rows(delta)
	else:
		_update_explosion(delta)
	_update_light()
	queue_redraw()


func _update_rows(delta: float) -> void:
	var move := _speed() * delta
	_roll += move / _radius
	_dist += move

	# Move in small sub-steps so a fast row can never jump over the ball in one frame.
	var steps := maxi(1, ceili(move / (_radius * 0.25)))
	for i in steps:
		for row in _rows:
			row.y += move / steps
		var hit := _hit_row()
		if not hit.is_empty() and not Settings.ghost:
			if _shields > 0:
				# Passes through: this row can't hit the ball again.
				_shields -= 1
				hit.ghosted = true
				_show_shields()
				if Settings.vibration:
					Input.vibrate_handheld(60)
			else:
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
	_update_trail()


## Pixels per second so a row crosses the full screen (plus its own height) in _cross_ms
## (twice as long with the SPEEDHACK cheat).
func _speed() -> float:
	var ms := _cross_ms * (Settings.SLOW_FACTOR if Settings.slow_motion else 1.0)
	return (_view.y + _square) / (ms / 1000.0)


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


func _show_shields() -> void:
	$HUD/Shields.visible = Settings.shields
	$HUD/Shields.text = "Shields: %d" % _shields


## The row whose cube the ball touches ({} if none); rows already passed through don't count.
func _hit_row() -> Dictionary:
	for row in _rows:
		if not row.get("ghosted", false) and _row_hits(row):
			return row
	return {}


func _hits_obstacle() -> bool:
	return not _hit_row().is_empty()


func _row_hits(row: Dictionary) -> bool:
	var center := Vector2(_ball_x, _ball_y)
	var limit := _radius * HIT_FORGIVENESS
	for lane in row.lanes:
		var rect := _square_rect(lane, row.y)
		var nearest := Vector2(
			clampf(center.x, rect.position.x, rect.end.x),
			clampf(center.y, rect.position.y, rect.end.y)
		)
		if center.distance_to(nearest) < limit:
			return true
	return false


## The cube's footprint on the ground (what the ball collides with).
func _square_rect(lane: int, top: float) -> Rect2:
	return Rect2(_lane_center(lane) - _square * 0.5, top, _square, _square)


func _die() -> void:
	_alive = false
	_dead_time = 0.0
	if Settings.vibration:
		Input.vibrate_handheld(250)
	$Boom.play()
	_explode()
	if not Settings.ghost and Settings.submit_score(_score):
		_best = _score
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
					"c": _ball_color.darkened(randf() * 0.45),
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
		var new_lane := clampi(lane, 0, LANES - 1)
		if new_lane != _lane:
			_trail.append(PackedVector2Array([Vector2(_lane_center(new_lane), _dist)]))
		_lane = new_lane
		_ball_x = _lane_center(_lane)  # instant: the ball teleports to the new lane


# --- Track in the snow ---------------------------------------------------------


func _update_trail() -> void:
	var seg: PackedVector2Array = _trail.back()
	if _dist - seg[seg.size() - 1].y >= TRAIL_STEP:
		seg.append(Vector2(_ball_x, _dist))
		_trail[_trail.size() - 1] = seg
	# Forget segments whose newest point has rolled off the bottom of the screen.
	while _trail.size() > 1 and _trail_y(_trail[0][_trail[0].size() - 1].y) > _view.y + _radius:
		_trail.pop_front()


## Screen y of a track point made when the ball had rolled `made_at` px.
func _trail_y(made_at: float) -> float:
	return _ball_y + (_dist - made_at)


# --- Light -------------------------------------------------------------------


## Position in the day/night cycle, 0..1 (smooth: includes progress toward the next point).
func cycle_phase() -> float:
	var progress := float(_score)
	if not _rows.is_empty():
		var row: Dictionary = _rows.back()
		progress += clampf((row.y + _square) / (_ball_y + _radius + _square), 0.0, 0.999)
	return fposmod(progress + CYCLE_OFFSET, CYCLE_POINTS) / CYCLE_POINTS


## Sun goes right -> left during the day part, then night; a soft dawn and dusk.
func _update_light() -> void:
	var t := cycle_phase()
	var u := t / DAY_PART  # 0..1 while the sun is up
	if t < DAY_PART:
		var arc := sin(u * PI)
		_sunlight = clampf(arc * 5.0, 0.0, 1.0)
		_sun_height = arc
		_sun_pos = Vector2(lerpf(_view.x * 1.15, -_view.x * 0.15, u), -_view.y * 0.06 * arc)
	else:
		_sunlight = 0.0
		_sun_height = 0.0
	_to_sun = (_sun_pos - _view * 0.5).normalized()

	var light := NIGHT_LIGHT.lerp(Color.WHITE, _sunlight)
	# Warm light while the sun is low: strongest just after sunrise / before sunset.
	var dusk := 0.0
	if t < DAY_PART:
		dusk = clampf(1.0 - absf(_sun_height - 0.2) * 4.0, 0.0, 1.0) * 0.6
	_daylight.color = light.lerp(light * DUSK_TINT, dusk)

	var mat: ShaderMaterial = _ground.material
	mat.set_shader_parameter("scroll", fposmod(_dist, TILE))
	mat.set_shader_parameter("sun_dir", _to_sun)
	mat.set_shader_parameter("sun_height", _sun_height)
	mat.set_shader_parameter("sunlight", _sunlight)
	mat.set_shader_parameter("time", _time)


## Shadow offset of a point `height` px above the ground.
func _shadow_offset(height: float) -> Vector2:
	if _sunlight <= 0.0:
		return Vector2.ZERO
	var angle := lerpf(deg_to_rad(12.0), deg_to_rad(65.0), _sun_height)
	return -_to_sun * height / tan(angle)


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
	_draw_sun()
	_draw_trail()
	# Shadows first, so no shadow ever falls on top of a cube.
	for row in _rows:
		for lane in row.lanes:
			_draw_cube_shadow(lane, row)
	if _alive:
		_draw_ball_shadow()
	# Far cubes, then the ball, then cubes that already passed it (nearer the camera).
	for row in _rows:
		if row.y + _square <= _ball_y:
			_draw_row(row)
	if _alive:
		_draw_ball(Vector2(_ball_x, _ball_y))
	for row in _rows:
		if row.y + _square > _ball_y:
			_draw_row(row)
	if not _alive:
		_draw_explosion()

	if _debug_overlay:
		var text := (
			"cross %d ms  lane %d  rows %d  sun %.2f  %d fps"
			% [_cross_ms, _lane, _rows.size(), cycle_phase(), Engine.get_frames_per_second()]
		)
		draw_string(
			_score_label.get_theme_default_font(),
			Vector2(24, _view.y - 30),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			34,
			Color(0.5, 0.5, 0.5)
		)


func _draw_sun() -> void:
	if _sunlight <= 0.0:
		return
	var glow := Color(1.0, 0.93, 0.7)
	for i in 8:
		var k := float(i) / 8.0
		glow.a = 0.05 * _sunlight
		draw_circle(_sun_pos, _view.x * (0.42 - 0.38 * k), glow, true, -1.0, true)
	draw_circle(_sun_pos, _view.x * 0.05, Color(1, 0.98, 0.88, _sunlight), true, -1.0, true)


## A groove pressed into the snow: dark furrow with lighter banks on both sides.
func _draw_trail() -> void:
	var furrow := _bg_color.lerp(Color(0.55, 0.6, 0.78), 0.16).darkened(0.05)
	var bank := _bg_color.lerp(Color.WHITE, 0.7)
	var width := _radius * 0.8
	# The groove wall on the sun's side lies in shadow, the opposite wall catches light.
	var sun_side := 1.0 if _to_sun.x >= 0.0 else -1.0
	var depth := 0.4 + 0.6 * _sunlight
	for i in _trail.size():
		var seg := _trail[i]
		var pts := PackedVector2Array()
		for p in seg:
			pts.append(Vector2(p.x, _trail_y(p.y)))
		if i == _trail.size() - 1 and _alive:
			pts.append(Vector2(_ball_x, _ball_y))  # the newest point is under the ball
		if pts.size() < 2:
			continue
		var edge := Vector2(width * 0.5 + 3.0, 0.0)
		draw_polyline(pts, Color(furrow, 0.9), width, true)
		var shade_x := Vector2(sun_side * width * 0.3, 0.0)
		draw_polyline(
			_shifted(pts, shade_x), Color(furrow.darkened(0.12), 0.5 * depth), width * 0.4, true
		)
		draw_polyline(_shifted(pts, -shade_x), Color(bank, 0.35 * depth), width * 0.25, true)
		draw_polyline(_shifted(pts, edge), bank, 4.0, true)
		draw_polyline(_shifted(pts, -edge), bank, 4.0, true)


static func _shifted(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + by)
	return out


func _draw_ball_shadow() -> void:
	if _sunlight <= 0.0:
		return
	var off := _shadow_offset(_radius)
	var c := Vector2(_ball_x, _ball_y) + off * 0.9
	var shade := Color(0.1, 0.12, 0.25, 0.22 * _sunlight)
	var pts := PackedVector2Array()
	var stretch := 1.0 + off.length() / _radius * 0.35
	var ang := off.angle()
	for i in 32:
		var a := TAU * i / 32.0
		var v := Vector2(cos(a) * stretch, sin(a)) * _radius * 0.95
		pts.append(c + v.rotated(ang))
	draw_colored_polygon(pts, shade)


func _draw_ball(c: Vector2) -> void:
	var r := _radius
	var base := _ball_color
	# Sphere shading: dark rim, then layers shrinking toward the lit side.
	var away := -_to_sun if _sunlight > 0.0 else Vector2(0.3, 0.6).normalized()
	var dark := base.darkened(0.25 + 0.2 * _sunlight)
	draw_circle(c, r, dark, true, -1.0, true)
	const LAYERS := 7
	for i in LAYERS:
		var k := float(i + 1) / LAYERS
		var col := dark.lerp(base, k)
		draw_circle(c - away * r * 0.22 * k, r * (1.0 - 0.3 * k), col, true, -1.0, true)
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
			Color(base.darkened(0.25), 0.55),
			r * 0.07 * cos(a) + 1.5,
			true
		)
	# Highlight toward the light.
	var toward := -away
	var hl := Color(1, 1, 1, 0.22 + 0.35 * _sunlight)
	draw_circle(c + toward * r * 0.45, r * 0.26, hl, true, -1.0, true)
	draw_circle(c + toward * r * 0.52, r * 0.11, Color(1, 1, 1, hl.a + 0.2), true, -1.0, true)
	draw_arc(c, r, 0.0, TAU, 64, base.darkened(0.5), 4.0, true)


func _draw_explosion() -> void:
	var t := clampf(_dead_time / EXPLOSION_TIME, 0.0, 1.0)
	# Expanding shock ring that fades out quickly.
	if t < 0.4:
		var k := t / 0.4
		var ring := _ball_color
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


# --- Jelly cubes ---------------------------------------------------------------


## The camera sits above the ball, behind the bottom of the screen: cube tops lean away from
## it, so cubes left of center show their right side, cubes on the right their left side.
func _camera() -> Vector2:
	return Vector2(_view.x * 0.5, _view.y * 1.6)


## Where a point `h` px above ground point `p` appears on screen.
func _lift(p: Vector2, h: float) -> Vector2:
	var cam_h := _view.y * 1.8
	return p + (p - _camera()) * (h / (cam_h - h))


## Current jelly sway of a cube: x shift of its top face and a height factor.
func _wobble(row: Dictionary, lane: int) -> Vector2:
	var phase: float = row.seed + lane * 1.7
	var w := TAU * WOBBLE_HZ * _time + phase
	var sway := sin(w) * 0.8 + sin(w * 2.3 + 1.1) * 0.2
	return Vector2(sway * WOBBLE_AMOUNT * _square, 1.0 + 0.06 * sin(w * 2.0 + 0.5))


static func _corners(rect: Rect2) -> Array[Vector2]:
	return [
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	]


## Corners of the cube's top face: lifted, swaying sideways, slightly squeezed.
func _cube_top(rect: Rect2, wob: Vector2) -> Array[Vector2]:
	var h := _square * CUBE_HEIGHT * wob.y
	var squeeze := (wob.y - 1.0) * _square * 0.5  # taller = thinner, like jelly
	var top: Array[Vector2] = []
	for p in _corners(rect.grow(-_square * 0.03 - squeeze)):
		top.append(_lift(p, h) + Vector2(wob.x, 0))
	return top


## Quad corners -> polygon with rounded corners (quadratic curves).
static func _rounded(q: Array[Vector2], radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	const N := 5
	for i in 4:
		var c := q[i]
		var a := c + (q[(i + 3) % 4] - c).normalized() * radius
		var b := c + (q[(i + 1) % 4] - c).normalized() * radius
		for k in N + 1:
			var t := float(k) / N
			out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out


func _draw_cube_shadow(lane: int, row: Dictionary) -> void:
	if _sunlight <= 0.0:
		return
	var rect := _square_rect(lane, row.y)
	var wob := _wobble(row, lane)
	var off := _shadow_offset(_square * CUBE_HEIGHT * wob.y) + Vector2(wob.x * 0.6, 0)
	var base := _rounded(_corners(rect), _square * 0.2)
	var pts := base.duplicate()
	for p in base:
		pts.append(p + off)
	# Light passing through the jelly tints its shadow.
	var shade := Color(0.08, 0.1, 0.25).lerp(_cube_color, 0.3)
	shade.a = 0.26 * _sunlight
	draw_colored_polygon(Geometry2D.convex_hull(pts), shade)


func _draw_row(row: Dictionary) -> void:
	for lane in row.lanes:
		_draw_cube(_square_rect(lane, row.y), _wobble(row, lane), row.seed + lane)


## A wobbling, glossy jelly cube: a rounded body (the visible sides) and a lighter top.
func _draw_cube(rect: Rect2, wob: Vector2, seed: float) -> void:
	var light := Vector3(_to_sun.x, _to_sun.y, 0.5 + _sun_height).normalized()
	var radius := _square * 0.2
	var bottom := _rounded(_corners(rect), radius)
	var top_q := _cube_top(rect, wob)
	var top := _rounded(top_q, radius * 0.9)
	var center := (rect.get_center() + (top_q[0] + top_q[2]) * 0.5) * 0.5

	# Body: hull of base and top; each vertex shaded by which way that side faces.
	var shade := {}
	for p in bottom:
		shade[p] = _side_color(p - center, light).darkened(0.12)
	for p in top:
		shade[p] = _side_color(p - center, light)
	var hull := Geometry2D.convex_hull(bottom + top)
	hull.remove_at(hull.size() - 1)  # closed loop -> open polygon
	var cols := PackedColorArray()
	for p in hull:
		cols.append(shade.get(p, _side_color(p - center, light)))
	draw_polygon(hull, cols)
	# Light shining through the jelly glows along its base.
	var glow := _jelly(1.25, 0.25)
	glow.a = 0.55
	draw_polyline(bottom.slice(10, 22), glow, _square * 0.035, true)

	# Top face, lighter in the middle where light shines through the jelly.
	var lambert := maxf(light.z, 0.0) * _sunlight
	var top_col := _jelly(0.92 + 0.25 * lambert, 0.1 * lambert)
	draw_colored_polygon(top, top_col)
	var mid := (top_q[0] + top_q[1] + top_q[2] + top_q[3]) * 0.25
	var inner := PackedVector2Array()
	for p in top:
		inner.append(mid + (p - mid) * 0.72)
	draw_colored_polygon(inner, top_col.lerp(Color.WHITE, 0.08))

	# Glossy rim, highlight on the sun's side and a couple of tiny bubbles.
	var rim := top_col.lerp(Color.WHITE, 0.45)
	rim.a = 0.75
	var loop := top.duplicate()
	loop.append(top[0])
	draw_polyline(loop, rim, 3.0, true)
	var toward := _to_sun if _sunlight > 0.0 else Vector2(-0.4, -0.9).normalized()
	var hl_c := mid + toward * _square * 0.24
	var hl := Color(1, 1, 1, 0.2 + 0.45 * _sunlight)
	var ang := toward.angle() + PI * 0.5
	_draw_ellipse(hl_c, Vector2(_square * 0.2, _square * 0.065), ang, hl)
	_draw_ellipse(hl_c, Vector2(_square * 0.08, _square * 0.03), ang, Color(1, 1, 1, hl.a))
	var bubble := Color(1, 1, 1, 0.22)
	for k in 2:
		var a := seed * 3.1 + k * 2.4
		var p := mid + Vector2(cos(a), sin(a)) * _square * (0.12 + 0.08 * k)
		draw_arc(p, _square * (0.035 - 0.012 * k), 0, TAU, 16, bubble, 3.0, true)


## Jelly base color scaled by `light`, lifted toward white by `gloss`. Dark colors get a
## slight bluish lift so black jelly still shows its shape.
func _jelly(light: float, gloss: float) -> Color:
	var lift := 0.14 * (1.0 - _cube_color.get_luminance())
	var c := _cube_color.lerp(Color(0.3, 0.33, 0.45), lift)
	var out := (c * light).lerp(Color.WHITE, gloss)
	out.a = 0.95
	return out


## Color of the cube's side whose outward direction (on screen) is `dir`.
func _side_color(dir: Vector2, light: Vector3) -> Color:
	var n := Vector3(dir.x, dir.y, 0.0).normalized()
	var lambert := maxf(n.dot(light), 0.0) * _sunlight
	return _jelly(0.68 + 0.4 * lambert, 0.08 * lambert)


func _draw_ellipse(c: Vector2, radii: Vector2, angle: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(c + Vector2(cos(a) * radii.x, sin(a) * radii.y).rotated(angle))
	draw_colored_polygon(pts, col)
