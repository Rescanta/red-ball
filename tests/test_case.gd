extends RefCounted
## Base class for tests. Subclasses define `func test_*() -> void` methods.
## Each test gets a fresh game scene in `game`, frozen so only `step()` advances it.

const GAME_SCENE := preload("res://scenes/game.tscn")
const GAME_SCRIPT := preload("res://scripts/game.gd")
const DT := 1.0 / 60.0

var game: Node2D
var tree: SceneTree
var failures: Array[String] = []


func setup(scene_tree: SceneTree) -> void:
	tree = scene_tree
	GAME_SCRIPT.start_score = 0
	# Fresh default settings in a scratch file: never read or write the real save.
	var settings: Node = scene_tree.root.get_node("Settings")
	settings.save_path = "user://test_save.cfg"
	DirAccess.remove_absolute(settings.save_path)
	settings.load_save()
	game = GAME_SCENE.instantiate()
	tree.root.add_child(game)
	game.process_mode = Node.PROCESS_MODE_DISABLED  # tests drive it via step()


func teardown() -> void:
	game.free()


## Advance the game by `frames` frames of `dt` seconds each.
func step(frames: int = 1, dt: float = DT) -> void:
	for i in frames:
		game._process(dt)


## Simulate a finger touching (press + release) at horizontal position x.
func touch(x: float) -> void:
	var e := InputEventScreenTouch.new()
	e.position = Vector2(x, game._view.y * 0.8)
	e.pressed = true
	game._unhandled_input(e)
	e = e.duplicate()
	e.pressed = false
	game._unhandled_input(e)


## Steer the ball into the current row's free lane (perfect-reflex bot).
func dodge() -> void:
	var cur: Dictionary = game._rows.back()
	for lane in 3:
		if not cur.lanes.has(lane):
			game._move(lane - game._lane)


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)


func check_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [msg, str(expected), str(actual)])


func check_near(actual: float, expected: float, tol: float, msg: String) -> void:
	if absf(actual - expected) > tol:
		failures.append("%s: expected %s ± %s, got %s" % [msg, expected, tol, actual])
