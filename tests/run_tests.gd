extends SceneTree
## Minimal headless test runner.
## Finds test_*.gd anywhere under ROOTS and runs every method starting with "test_".
## Usage: godot --headless --path . -s res://tests/run_tests.gd
## Exit code 0 = all passed, 1 = failures or fewer than MIN_TESTS tests found.

const ROOTS: Array[String] = ["res://tests", "res://core", "res://features", "res://app"]
## The exact number of tests, so that even one file going missing in a move is noticed.
## Raise it when you add tests; lower it only when you delete tests on purpose.
const MIN_TESTS: int = 322

var _failures: Array[String] = []
var _current := ""

func _initialize() -> void:
	var passed := 0
	var total := 0
	var files: Array[String] = []
	for root_dir in ROOTS:
		_collect(root_dir, files)
	files.sort()
	for f in files:
		var script: GDScript = load(f)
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
	if total < MIN_TESTS:
		_failures.append("found only %d tests, expected at least %d (MIN_TESTS): is a test file missing?" % [total, MIN_TESTS])
	elif total > MIN_TESTS:
		print("NOTE: raise MIN_TESTS in tests/run_tests.gd to %d, so a missing test is noticed" % total)
	for msg in _failures:
		printerr("FAIL " + msg)
	quit(0 if _failures.is_empty() else 1)

## Adds the paths of all test files in dir_path and its subfolders. A root may not exist.
func _collect(dir_path: String, out: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	for f in DirAccess.get_files_at(dir_path):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			out.append(dir_path.path_join(f))
	for d in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(d), out)

func fail(msg: String) -> void:
	_failures.append("%s: %s" % [_current, msg])
