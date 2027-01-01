# layer: sim
class_name SaveSystem
extends RefCounted
## Whole-city saves as JSON files: <dir>/<name>.json. Written via a temp file so a crash
## mid-save can't destroy the previous save.

const DEFAULT_DIR := "user://saves"
const REQUIRED_KEYS: Array[String] = [
	"version", "width", "height", "terrain", "net", "zone", "building", "power", "water", "buildings",
]

static func path_for(save_name: String, dir: String = DEFAULT_DIR) -> String:
	return "%s/%s.json" % [dir, save_name.strip_edges().validate_filename()]

## Returns "" on success, else a human-readable reason.
static func save(state: CityState, save_name: String, dir: String = DEFAULT_DIR) -> String:
	if save_name.strip_edges().is_empty():
		return "Save name is empty"
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return "Can't create save folder"
	var path := path_for(save_name, dir)
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return "Can't write save file"
	f.store_string(JSON.stringify(state.to_dict()))
	f.close()
	if DirAccess.rename_absolute(tmp, path) != OK:
		return "Can't finish writing save file"
	return ""

## Parsed save dictionary, or {} if missing, corrupt or from another version.
static func read_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()  # instance parse: corrupt saves are expected, don't log engine errors
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = json.data
	for k in REQUIRED_KEYS:
		if not d.has(k):
			return {}
	if int(d["version"]) != CityState.VERSION:
		return {}
	return d

## Loaded city, or null if the save is unusable.
static func load_city(save_name: String, dir: String = DEFAULT_DIR) -> CityState:
	var d := read_dict(path_for(save_name, dir))
	return null if d.is_empty() else city_from_dict(d)

## A city built from an untrusted dictionary (a file or a network snapshot), or null.
static func city_from_dict(d: Dictionary) -> CityState:
	for k in REQUIRED_KEYS:
		if not d.has(k):
			return null
	if int(d["version"]) != CityState.VERSION:
		return null
	var s := CityState.from_dict(d)
	var n := s.grid.size()
	if s.grid.terrain.size() != n or s.grid.net.size() != n or s.grid.zone.size() != n \
			or s.grid.building.size() != n or s.grid.power.size() != n or s.grid.water.size() != n:
		return null
	return s

## Valid saves, newest first: [{name, day, population, modified}].
static func list_saves(dir: String = DEFAULT_DIR) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var path := "%s/%s" % [dir, f]
		var d := read_dict(path)
		if d.is_empty():
			continue
		var stats: Dictionary = d.get("stats", {})
		out.append({
			"name": f.trim_suffix(".json"),
			"day": int(d.get("day", 0)),
			"population": int(stats.get("population", 0)),
			"modified": FileAccess.get_modified_time(path),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["modified"] > b["modified"] if a["modified"] != b["modified"] else a["name"] < b["name"])
	return out

static func delete_save(save_name: String, dir: String = DEFAULT_DIR) -> bool:
	return DirAccess.remove_absolute(path_for(save_name, dir)) == OK
