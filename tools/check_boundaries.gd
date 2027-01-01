extends SceneTree
## Checks the dependency rules of tools/boundary_rules.gd on the project's files.
## Exit code 0 = all respected, 1 = violations (listed on stderr).

const ROOTS: Array[String] = ["core", "app", "features"]
const EXTENSIONS: Array[String] = ["gd", "tscn", "tres", "gdshader", "gdshaderinc"]

func _initialize() -> void:
	var files: Dictionary = {}
	for dir in ROOTS:
		_collect(dir, files)
	var autoloads: Dictionary = {}
	for setting: Dictionary in ProjectSettings.get_property_list():
		var key: String = setting["name"]
		if key.begins_with("autoload/"):
			var path: String = ProjectSettings.get_setting(key)
			autoloads[key.trim_prefix("autoload/")] = path.trim_prefix("*").trim_prefix("res://")
	var rules: RefCounted = load("res://tools/boundary_rules.gd").new()
	var problems: Array[String] = rules.check(files, autoloads)
	for problem in problems:
		printerr("BOUNDARY " + problem)
	print("%d files checked, %d boundary violations" % [files.size(), problems.size()])
	quit(0 if problems.is_empty() and not files.is_empty() else 1)

func _collect(dir: String, files: Dictionary) -> void:
	for f in DirAccess.get_files_at("res://" + dir):
		if EXTENSIONS.has(f.get_extension()):
			files[dir.path_join(f)] = FileAccess.get_file_as_string("res://" + dir.path_join(f))
	for sub in DirAccess.get_directories_at("res://" + dir):
		_collect(dir.path_join(sub), files)
