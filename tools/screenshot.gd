extends SceneTree
## Boots the main scene, waits N frames, saves a PNG, quits.
## User args (after --): --out=path.png --frames=N  (other args are passed through
## and readable by the game via OS.get_cmdline_user_args(), e.g. --demo)

var _frames := 90
var _out := "res://screenshots/latest.png"
var _count := 0

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--frames="):
			_frames = int(a.substr(9))
	change_scene_to_file.call_deferred(ProjectSettings.get_setting("application/run/main_scene"))

func _process(_delta: float) -> bool:
	_count += 1
	if _count >= _frames:
		var img := root.get_viewport().get_texture().get_image()
		var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		img.save_png(path)
		print("screenshot saved: ", path)
		return true
	return false
