extends SceneTree
## Runs every tests/test_*.gd file. Usage: tools/test.sh  (exit code 1 on failure)

var _done := false


# Tests run on the first frame: nodes added during _initialize aren't ready yet.
func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	_run_all()
	return true


func _run_all() -> void:
	var total := 0
	var failed := 0
	var dir := DirAccess.open("res://tests")
	var files := Array(dir.get_files()).filter(
		func(f: String) -> bool: return f.begins_with("test_") and f.ends_with(".gd")
	)
	files.sort()
	for file in files:
		if file == "test_case.gd":
			continue
		var script: GDScript = load("res://tests/" + file)
		for m in script.get_script_method_list():
			var name: String = m.name
			if not name.begins_with("test_"):
				continue
			total += 1
			var t = script.new()
			t.setup(self)
			t.call(name)
			t.teardown()
			if t.failures.is_empty():
				print("  ok    %s :: %s" % [file, name])
			else:
				failed += 1
				print("  FAIL  %s :: %s" % [file, name])
				for f in t.failures:
					print("          - " + f)
	print("\n%d tests, %d failed" % [total, failed])
	quit(1 if failed > 0 else 0)
