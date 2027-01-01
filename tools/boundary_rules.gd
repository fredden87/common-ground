extends RefCounted
## The dependency rules between core/, app/ and features/ (docs/vertical-slice-migration.md).
## Pure: takes file texts, returns the violations. Run by tools/check_boundaries.sh.
##
## 1. core uses neither features nor app.
## 2. A feature uses core, other features, and from app only GameSession and Commands.
## 3. No two features depend on each other, directly or through others.
## 4. A file with the line "# layer: sim" extends RefCounted, uses no nodes, rendering, networking,
##    input or autoloads, and refers only to other marked files. REQUIRED_SIM must be marked.
## Scripts name other files by class_name, autoload or res:// path, so that this check sees them.
## Test files may use anything from any layer, but still count for rule 3.

const MARKER := "# layer: sim"
const REQUIRED_SIM: Array[String] = ["Simulation", "Commands"]
const APP_ALLOWED: Array[String] = ["GameSession", "Commands"]
## The only engine classes simulation code may name. Everything else in ClassDB is refused.
const SIM_ENGINE_CLASSES: Array[String] = ["Object", "RefCounted", "RandomNumberGenerator", "FileAccess", "DirAccess", "HashingContext", "JSON", "Marshalls"]
## Global functions that would make peers differ, or reach outside the marked files.
const SIM_FORBIDDEN_CALLS: Array[String] = ["randf", "randi", "randf_range", "randi_range", "randfn", "randomize", "seed", "get_tree", "get_node"]

var _files: Dictionary = {}    ## path -> text with comments removed
var _marked: Dictionary = {}   ## path -> true
var _classes: Dictionary = {}  ## class_name or autoload -> path
var _problems: Array[String] = []
var _token := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*'|#[^\\n]*")
var _string := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*'")
var _path := RegEx.create_from_string("res://([\\w/.-]+)")
## Loading by uid or relative path, which would hide a dependency from this check.
var _hidden_path := RegEx.create_from_string("[\"']uid://|(?:(?<![\\w.])(?:preload|load|extends)|\\bResourceLoader\\.load)[\\s(]+[\"'](?!res://|user://)")
## Array methods that use the global random numbers. Rng.shuffle(array) takes an argument, so it passes.
var _array_random := RegEx.create_from_string("\\.(shuffle(?=\\(\\s*\\))|pick_random\\b)")
var _name := RegEx.create_from_string("(?<![\\w.$%])[A-Za-z_]\\w*")
var _class_name := RegEx.create_from_string("(?m)^class_name\\s+(\\w+)")
var _extends := RegEx.create_from_string("(?m)^(?:class_name\\s+\\w+\\s+)?extends\\s+(\\S+)")

## files: path without res:// -> text. autoloads: name -> path. Returns one line per violation.
func check(files: Dictionary, autoloads: Dictionary) -> Array[String]:
	for path: String in files:
		var text: String = files[path]
		if path.ends_with(".gd"):
			if Array(text.split("\n")).any(func(line: String) -> bool: return line.strip_edges() == MARKER):
				_marked[path] = true
			text = _without_comments(text)
			var found := _class_name.search(text)
			if found != null:
				_classes[found.get_string(1)] = path
		_files[path] = text
	_classes.merge(autoloads, true)
	var edges: Dictionary = {}  # feature -> {feature it uses: "file -> file"}
	for path: String in _files:
		for target: String in _references(path):
			_check_reference(path, target, edges)
		if path.ends_with(".gd") and _hidden_path.search(_files[path]) != null:
			_problems.append("%s: use res:// paths, not uid:// or relative ones" % path)
		if _marked.has(path):
			_check_sim(path)
	_check_required()
	_check_cycles(edges)
	_problems.sort()
	return _problems

static func unit_of(path: String) -> String:
	var parts := path.split("/")
	return parts[1] if parts[0] == "features" and parts.size() > 2 else parts[0]

static func is_feature(path: String) -> bool:
	return path.begins_with("features/")

static func is_test(path: String) -> bool:
	return path.get_file().begins_with("test_")

func _without_comments(text: String) -> String:
	var out := ""
	var at := 0
	for m in _token.search_all(text):
		out += text.substr(at, m.get_start() - at)
		if not m.get_string().begins_with("#"):
			out += m.get_string()
		at = m.get_end()
	return out + text.substr(at)

## Names used in code, without what's inside strings or after a dot.
func _names(path: String) -> Dictionary:
	var out: Dictionary = {}
	for m in _name.search_all(_string.sub(_files[path], "\"\"", true)):
		out[m.get_string()] = true
	return out

## Files of the project that this file uses by path, class_name or autoload name.
func _references(path: String) -> Dictionary:
	var out: Dictionary = {}
	for m in _path.search_all(_files[path]):
		out[m.get_string(1)] = true
	if path.ends_with(".gd"):
		for used: String in _names(path):
			if _classes.has(used):
				out[_classes[used]] = true
	out.erase(path)
	return out

func _check_reference(path: String, target: String, edges: Dictionary) -> void:
	var from := unit_of(path)
	var to := unit_of(target)
	if from == to:
		return
	if is_feature(path) and is_feature(target):
		var used: Dictionary = edges.get_or_add(from, {})
		used[to] = "%s uses %s" % [path, target]
	if is_test(path):
		return
	if from == "core" and (to == "app" or is_feature(target)):
		_problems.append("%s: core must not use %s" % [path, target])
	elif is_feature(path) and to == "app" and not _app_allowed(target):
		_problems.append("%s: a feature may only use GameSession and Commands from app, not %s" % [path, target])

func _app_allowed(target: String) -> bool:
	return APP_ALLOWED.any(func(allowed: String) -> bool: return _classes.get(allowed, "") == target)

func _check_sim(path: String) -> void:
	var base := _extends.search(_files[path])
	if base == null or base.get_string(1) != "RefCounted":
		_problems.append("%s: simulation files must extend RefCounted" % path)
	for target: String in _references(path):
		if not _marked.has(target):
			_problems.append("%s: simulation uses %s, which isn't marked \"%s\"" % [path, target, MARKER])
	for m in _array_random.search_all(_string.sub(_files[path], "\"\"", true)):
		_problems.append("%s: simulation must not use the array method %s" % [path, m.get_string(1)])
	for used: String in _names(path):
		if SIM_FORBIDDEN_CALLS.has(used):
			_problems.append("%s: simulation must not use %s" % [path, used])
		elif ClassDB.class_exists(used) and not _classes.has(used) and not SIM_ENGINE_CLASSES.has(used):
			_problems.append("%s: simulation must not use the engine class %s" % [path, used])

func _check_required() -> void:
	for wanted in REQUIRED_SIM:
		if not _marked.has(_classes.get(wanted, "")):
			_problems.append("%s must be marked \"%s\"" % [wanted, MARKER])

## Reports each feature that can reach itself, with the links of one such loop.
func _check_cycles(edges: Dictionary) -> void:
	var reported: Dictionary = {}
	for start: String in edges:
		if reported.has(start):
			continue
		var loop := _path_back(start, edges)
		if loop.is_empty():
			continue
		var links: Array[String] = []
		for i in loop.size():
			reported[loop[i]] = true
			links.append(edges[loop[i]][loop[(i + 1) % loop.size()]])
		_problems.append("features depend on each other (%s): %s" % [" -> ".join(loop + [start]), "; ".join(links)])

## The shortest loop from start back to itself, as a list of features. Empty if there is none.
func _path_back(start: String, edges: Dictionary) -> Array:
	var queue: Array = [[start]]
	var seen: Dictionary = {}
	while not queue.is_empty():
		var trail: Array = queue.pop_front()
		for next: String in edges.get(trail[-1], {}):
			if next == start:
				return trail
			if not seen.has(next):
				seen[next] = true
				queue.append(trail + [next])
	return []
