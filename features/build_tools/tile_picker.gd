class_name TilePicker
extends Node3D
## Mouse ray → ground plane → tile. Publishes the hovered tile and draws a highlight.

signal hovered_changed(tile: Vector2i)

const NO_TILE := Vector2i(-1, -1)
const HIGHLIGHT_HEIGHT: float = 0.24  ## above sidewalks
const GROUND_EPSILON: float = 0.0001

var hovered: Vector2i = NO_TILE
var _highlight: MeshInstance3D

func _ready() -> void:
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * Defs.TILE_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://features/build_tools/tile_highlight.gdshader")
	_highlight = MeshInstance3D.new()
	_highlight.mesh = quad
	_highlight.material_override = mat
	_highlight.visible = false
	add_child(_highlight)

func _process(_delta: float) -> void:
	set_hover(_tile_under_mouse())

func set_hover(tile: Vector2i) -> void:
	if tile == hovered:
		return
	hovered = tile
	if _highlight != null:
		_highlight.visible = tile != NO_TILE
		if tile != NO_TILE:
			_highlight.position = tile_center(tile) + Vector3.UP * HIGHLIGHT_HEIGHT
	hovered_changed.emit(tile)

func _tile_under_mouse() -> Vector2i:
	var vp := get_viewport()
	var cam := vp.get_camera_3d()
	if cam == null or GameSession.state == null or vp.gui_get_hovered_control() != null:
		return NO_TILE
	var m := vp.get_mouse_position()
	if not vp.get_visible_rect().has_point(m):
		return NO_TILE
	return ray_to_tile(cam.project_ray_origin(m), cam.project_ray_normal(m), GameSession.state.grid)

# --- Pure maths (unit-tested) -------------------------------------------------------
static func tile_center(tile: Vector2i) -> Vector3:
	return Vector3((tile.x + 0.5) * Defs.TILE_SIZE, 0.0, (tile.y + 0.5) * Defs.TILE_SIZE)

static func world_to_tile(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / Defs.TILE_SIZE), floori(p.z / Defs.TILE_SIZE))

## Tile where the ray meets Y=0, or NO_TILE if it misses the ground or leaves the map.
static func ray_to_tile(origin: Vector3, dir: Vector3, g: Grid) -> Vector2i:
	if dir.y >= -GROUND_EPSILON or origin.y <= 0.0:
		return NO_TILE
	var tile := world_to_tile(origin + dir * (-origin.y / dir.y))
	return tile if g.in_bounds_v(tile) else NO_TILE
