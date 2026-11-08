extends SceneTree
## Minimal headless test runner.
## Discovers res://tests/test_*.gd, runs every method starting with "test_".
## Usage: godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = failures.

var _failures: Array[String] = []
var _current := ""

func _initialize() -> void:
	var passed := 0
	var total := 0
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		var script: GDScript = load("res://tests/" + f)
		if script == null or not script.can_instantiate():
			total += 1
			_failures.append("%s: failed to load/compile" % f)
			continue
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var inst = script.new()
			if inst.has_method("setup"):
				inst.call("setup")
			_current = "%s::%s" % [f, name]
			var before := _failures.size()
			inst.set("runner", self)
			inst.call(name)
			total += 1
			if _failures.size() == before:
				passed += 1
			if inst is Node:
				inst.free()
	print("\n%d/%d tests passed" % [passed, total])
	for msg in _failures:
		printerr("FAIL " + msg)
	quit(0 if _failures.is_empty() else 1)

func fail(msg: String) -> void:
	_failures.append("%s: %s" % [_current, msg])
