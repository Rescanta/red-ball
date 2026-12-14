extends ColorRect
## Snowy background for menu screens, tinted with the chosen background color.

var _time := 0.0


func _ready() -> void:
	var mat: ShaderMaterial = material
	mat.set_shader_parameter("base_color", Settings.color("bg"))
	mat.set_shader_parameter("sun_dir", Vector2(0.7, -0.7))
	mat.set_shader_parameter("sun_height", 0.75)
	mat.set_shader_parameter("sunlight", 1.0)
	resized.connect(_on_resized)
	_on_resized()


func _on_resized() -> void:
	(material as ShaderMaterial).set_shader_parameter("size", size)


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_time += delta
		(material as ShaderMaterial).set_shader_parameter("time", _time)
