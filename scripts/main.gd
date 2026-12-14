extends Node2D
## Smoke-test scene: a circle that follows your finger. Replace with the real game.

var _pos := Vector2(540, 960)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_pos = event.position
		queue_redraw()

func _draw() -> void:
	draw_circle(_pos, 60.0, Color.ORANGE)
	draw_string(ThemeDB.fallback_font, Vector2(40, 100), "Hello, phone!", HORIZONTAL_ALIGNMENT_LEFT, -1, 64)
