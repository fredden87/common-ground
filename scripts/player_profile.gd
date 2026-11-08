class_name PlayerProfile
extends RefCounted
## The local player's name and colour, remembered between sessions.

const DEFAULT_PATH := "user://profile.json"
const DEFAULT_NAME := "Player"
const MAX_NAME_LENGTH: int = 16

var display_name: String = DEFAULT_NAME
var color_index: int = 0

func set_display_name(value: String) -> void:
	display_name = clean_name(value)

func set_color_index(value: int) -> void:
	color_index = posmod(value, Defs.PLAYER_COLORS.size())

func color() -> Color:
	return Defs.PLAYER_COLORS[color_index]

static func clean_name(value: String) -> String:
	var v := value.strip_edges().left(MAX_NAME_LENGTH).strip_edges()
	return DEFAULT_NAME if v.is_empty() else v

func save(path: String = DEFAULT_PATH) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"name": display_name, "color": color_index}))
	f.close()
	return true

## A missing or damaged file simply gives the defaults.
static func load_from(path: String = DEFAULT_PATH) -> PlayerProfile:
	var p := PlayerProfile.new()
	if not FileAccess.file_exists(path):
		return p
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return p
	var d: Dictionary = json.data
	p.set_display_name(str(d.get("name", DEFAULT_NAME)))
	var c: Variant = d.get("color", 0)
	if typeof(c) == TYPE_FLOAT or typeof(c) == TYPE_INT:
		p.set_color_index(int(c))
	return p
