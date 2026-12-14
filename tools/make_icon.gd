extends SceneTree
## Renders the launcher icons from the real game visuals (ball on snow) into assets/icon/.
## Run via tools/make-icon.sh (needs a display; it uses an invisible Xvfb one).

const OUT := "res://assets/icon/"
const SIZE := 432

var _jobs := [
	# file, size, snow?, ball?, ball radius (fraction of size)
	["icon.png", 512, true, true, 0.3],
	["icon_background.png", SIZE, true, false, 0.0],
	["icon_foreground.png", SIZE, false, true, 0.24],  # inside the adaptive-icon safe zone
]
var _frame := 0
var _vp: SubViewport


func _initialize() -> void:
	load("res://scripts/game.gd").start_score = 22  # morning sun from the right


func _next() -> void:
	var job: Array = _jobs.front()
	_vp = SubViewport.new()
	_vp.size = Vector2i(job[1], job[1])
	_vp.transparent_bg = not job[2]
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_vp)
	var game: Node2D = load("res://scenes/game.tscn").instantiate()
	_vp.add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("HUD").visible = false
	game.get_node("Ground").visible = job[2]
	game._rows.clear()
	var v: Vector2 = game._view
	game._radius = v.x * job[4]
	game._ball_x = v.x * 0.5
	game._ball_y = v.y * (0.46 if job[2] else 0.5)
	game._dist = v.y
	game._trail.assign(
		[PackedVector2Array([Vector2(game._ball_x, 0.0), Vector2(game._ball_x, v.y)])]
	)
	game._roll = 0.35
	game._update_light()
	game._sun_pos = Vector2(v.x * 4.0, -v.y * 4.0)  # light from the sun, but no glow in view
	game._alive = job[3]
	if not job[3]:
		game._pieces.clear()
	game.queue_redraw()


func _process(_d: float) -> bool:
	if _vp == null:  # nodes added in _initialize would not be ready yet
		_next()
		return false
	_frame += 1
	if _frame < 4:  # let the noise texture and the viewport render
		return false
	_frame = 0
	var job: Array = _jobs.pop_front()
	_vp.get_texture().get_image().save_png(OUT + job[0])
	print("wrote ", OUT + job[0])
	_vp.queue_free()
	_vp = null
	return _jobs.is_empty()
