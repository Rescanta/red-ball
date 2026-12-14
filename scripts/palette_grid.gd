extends Control
## A grid of COLS x ROWS color cells. Tap (or slide a finger over) a cell to pick it.
## Row 0 is grey from white to black; every other row is one hue going from a pale tint,
## through the pure color, to a dark shade.

signal color_picked(color: Color)

const COLS := 15
const ROWS := 20
const GAP := 4.0

var selected := Color.WHITE:
	set(value):
		selected = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


static func palette_color(col: int, row: int) -> Color:
	var t := float(col) / (COLS - 1)
	if row == 0:
		return Color(1.0 - t, 1.0 - t, 1.0 - t)
	var hue := float(row - 1) / (ROWS - 1)
	if t < 0.5:
		return Color.from_hsv(hue, lerpf(0.12, 1.0, t / 0.5), 1.0)
	return Color.from_hsv(hue, 1.0, lerpf(1.0, 0.22, (t - 0.5) / 0.5))


static func all_colors() -> Array[Color]:
	var out: Array[Color] = []
	for row in ROWS:
		for col in COLS:
			out.append(palette_color(col, row))
	return out


func _cell_size() -> Vector2:
	return Vector2(size.x / COLS, size.y / ROWS)


func cell_at(pos: Vector2) -> Vector2i:
	var cell := _cell_size()
	return Vector2i(
		clampi(int(pos.x / cell.x), 0, COLS - 1), clampi(int(pos.y / cell.y), 0, ROWS - 1)
	)


func _gui_input(event: InputEvent) -> void:
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pos = event.position
	if pos.x < 0 or not Rect2(Vector2.ZERO, size).has_point(pos):
		return
	var c := cell_at(pos)
	var picked := palette_color(c.x, c.y)
	if picked != selected:
		selected = picked
		color_picked.emit(picked)
	accept_event()


func _draw() -> void:
	var cell := _cell_size()
	var sel_rect := Rect2()
	for row in ROWS:
		for col in COLS:
			var r := Rect2(Vector2(col, row) * cell, cell).grow(-GAP * 0.5)
			var c := palette_color(col, row)
			draw_rect(r, c)
			if c.is_equal_approx(selected):
				sel_rect = r
	# Outline the light cells of the grey row so white is visible on white snow.
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, cell.y)).grow(-1), Color(0, 0, 0, 0.15), false, 2)
	if sel_rect.size != Vector2.ZERO:
		draw_rect(sel_rect.grow(GAP), Color.BLACK, false, 6.0)
		draw_rect(sel_rect.grow(GAP - 6.0), Color.WHITE, false, 4.0)
