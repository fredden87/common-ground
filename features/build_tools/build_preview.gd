class_name BuildPreview
extends Node3D
## Translucent ghost of what the current tool would do, with a price or refusal label.
## Everything shown comes from the real Commands validation and cost code.

const GHOST_HEIGHT: float = 0.3
const LABEL_HEIGHT: float = 12.0
const COL_INVALID := Color(1.0, 0.08, 0.1)
const COL_BUILD := Color(0.55, 0.85, 1.0)
const COL_DEMOLISH := Color(0.74, 0.42, 1.0)  ## violet: amber looked like the invalid red on grass
const COL_ZONE: Dictionary = {
	Defs.Zone.R: Color(0.35, 0.92, 0.45),
	Defs.Zone.C: Color(0.32, 0.62, 1.0),
	Defs.Zone.I: Color(1.0, 0.84, 0.25),
}

var _tools: ToolController
var _multimesh: MultiMesh
var _label: Label3D
var _dirty: bool = false

func _ready() -> void:
	_tools = get_node("../ToolController")
	var picker: TilePicker = get_node("../TilePicker")
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * Defs.TILE_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://features/build_tools/ghost_tile.gdshader")
	quad.material = mat
	_multimesh = MultiMesh.new()
	_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_multimesh.use_colors = true
	_multimesh.mesh = quad
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = _multimesh
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0007
	_label.no_depth_test = true
	_label.font_size = 56
	_label.outline_size = 18
	_label.outline_modulate = Color(0.08, 0.09, 0.12, 0.9)
	_label.visible = false
	add_child(_label)
	_tools.drag_changed.connect(_mark_dirty)
	GameSession.stats_changed.connect(_mark_dirty)
	GameSession.tiles_changed.connect(_mark_dirty.unbind(1))
	_tools.tool_changed.connect(_mark_dirty.unbind(2))
	picker.hovered_changed.connect(_mark_dirty.unbind(1))

func _mark_dirty() -> void:
	_dirty = true

func _process(_delta: float) -> void:
	if _dirty:
		_dirty = false
		refresh()

func refresh() -> void:
	var cmd := _tools.current_command()
	if cmd.is_empty() or GameSession.state == null:
		_multimesh.instance_count = 0
		_label.visible = false
		return
	var info := describe(GameSession.state, cmd)
	var tiles: Array[Vector2i] = info["tiles"]
	var color: Color = info["color"]
	_multimesh.instance_count = tiles.size()
	for i in tiles.size():
		_multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY,
			TilePicker.tile_center(tiles[i]) + Vector3.UP * GHOST_HEIGHT))
		_multimesh.set_instance_color(i, color)
	_label.visible = not tiles.is_empty()
	if _label.visible:
		_label.text = info["label"]
		_label.modulate = Color(1.0, 0.72, 0.68) if not info["ok"] else Color(1.0, 0.98, 0.9)
		_label.position = TilePicker.tile_center(_label_tile(tiles)) + Vector3.UP * LABEL_HEIGHT

## Label sits over the end of the gesture, where the cursor is.
func _label_tile(tiles: Array[Vector2i]) -> Vector2i:
	if _tools.is_dragging():
		return _tools.drag_end
	return tiles[tiles.size() / 2]

# --- Pure logic (unit-tested) ----------------------------------------------------------
## Tiles the command would affect, always inside the map.
static func preview_tiles(state: CityState, cmd: Dictionary) -> Array[Vector2i]:
	var g := state.grid
	var out: Array[Vector2i] = []
	match str(cmd.get("type", "")):
		Commands.ROAD_LINE, Commands.POWER_LINE:
			for p in CommandUtil.road_path(cmd):
				if g.in_bounds_v(p):
					out.append(p)
			return out
		Commands.ZONE_RECT:
			out = CmdZone.zone_tiles(state, CommandUtil.cmd_rect(cmd), int(cmd["zone"]))
			if not out.is_empty():
				return out
			return _rect_tiles(g, CommandUtil.cmd_rect(cmd))
		Commands.DEZONE_RECT, Commands.BULLDOZE_RECT:
			return _rect_tiles(g, CommandUtil.cmd_rect(cmd))
		Commands.PLACE_BUILDING:
			return _rect_tiles(g, CmdBuild.footprint_rect(cmd))
	return out

static func _rect_tiles(g: Grid, rect: Rect2i) -> Array[Vector2i]:
	var r := g.clip(rect)
	var out: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(Vector2i(x, y))
	return out

static func color_for(cmd: Dictionary, ok: bool) -> Color:
	if not ok:
		return COL_INVALID
	match str(cmd.get("type", "")):
		Commands.ZONE_RECT:
			return COL_ZONE[int(cmd["zone"])]
		Commands.DEZONE_RECT, Commands.BULLDOZE_RECT:
			return COL_DEMOLISH
	return COL_BUILD

## "$120" / "Free" when valid, otherwise the reason from validation.
static func label_for(reason: String, cost: int) -> String:
	if reason != "":
		return reason
	return "Free" if cost == 0 else "$%d" % cost

static func describe(state: CityState, cmd: Dictionary) -> Dictionary:
	var reason := Commands.validate(state, cmd)
	var ok := reason == ""
	return {
		"tiles": preview_tiles(state, cmd),
		"ok": ok,
		"color": color_for(cmd, ok),
		"label": label_for(reason, Commands.cost(state, cmd)),
	}
