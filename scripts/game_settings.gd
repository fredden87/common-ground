class_name GameSettings
extends RefCounted
## Player preferences, remembered between sessions.

enum Quality { LOW, MEDIUM, HIGH }

const DEFAULT_PATH := "user://settings.json"

var volume: float = 1.0
var ui_scale: float = 1.0
var edge_scroll: bool = false
var quality: int = Quality.HIGH

func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)

func set_ui_scale(v: float) -> void:
	ui_scale = UiScale.clamped(v)

func set_quality(q: int) -> void:
	quality = clampi(q, Quality.LOW, Quality.HIGH)

## Which effects each quality level keeps on.
static func features(q: int) -> Dictionary:
	return {
		"shadows": q >= Quality.MEDIUM,
		"glow": q >= Quality.MEDIUM,
		"ssao": q >= Quality.HIGH,
		"ssil": q >= Quality.HIGH,
		"dof": q >= Quality.HIGH,
	}

static func apply_quality(q: int, env: Environment, sun: DirectionalLight3D) -> void:
	var f := features(q)
	sun.shadow_enabled = f["shadows"]
	env.glow_enabled = f["glow"]
	env.ssao_enabled = f["ssao"]
	env.ssil_enabled = f["ssil"]

func save(path: String = DEFAULT_PATH) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"volume": volume, "ui_scale": ui_scale, "edge_scroll": edge_scroll, "quality": quality}))
	file.close()
	return true

## A missing or damaged file simply gives the defaults; odd values are clamped.
static func load_from(path: String = DEFAULT_PATH) -> GameSettings:
	var s := GameSettings.new()
	if not FileAccess.file_exists(path):
		return s
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return s
	var d: Dictionary = json.data
	s.set_volume(_number(d, "volume", s.volume))
	s.set_ui_scale(_number(d, "ui_scale", s.ui_scale))
	s.set_quality(int(_number(d, "quality", s.quality)))
	var edge: Variant = d.get("edge_scroll", false)
	s.edge_scroll = typeof(edge) == TYPE_BOOL and edge
	return s

static func _number(d: Dictionary, key: String, fallback: float) -> float:
	var v: Variant = d.get(key, fallback)
	return float(v) if typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT else fallback
