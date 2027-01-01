class_name OverlayView
extends Node3D
## The heatmap drawn over the ground. Only does work while a mode is on, and at most
## twice a second however fast the simulation runs.

signal mode_changed(mode: int)

const HEIGHT: float = 0.26    ## above sidewalks, below build previews
const REFRESH_SECONDS: float = 0.5

var session: Node = null  ## tests inject their own
var mode: int = OverlayData.Mode.NONE
var _plane: MeshInstance3D
var _material: ShaderMaterial
var _texture: ImageTexture = null
var _dirty: bool = false
var _since_refresh: float = 0.0

func _ready() -> void:
	if session == null:
		session = GameSession
	_material = ShaderMaterial.new()
	_material.shader = load("res://features/happiness/overlay.gdshader")
	_plane = MeshInstance3D.new()
	_plane.mesh = PlaneMesh.new()
	_plane.material_override = _material
	_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plane.visible = false
	add_child(_plane)
	session.stats_changed.connect(_mark_dirty)
	session.city_changed.connect(_on_city_changed)

func _mark_dirty() -> void:
	_dirty = true

func _on_city_changed() -> void:
	_texture = null
	if session.has_city():
		var world: float = session.state.grid.width * Defs.TILE_SIZE
		(_plane.mesh as PlaneMesh).size = Vector2.ONE * world
		_plane.position = Vector3(world * 0.5, HEIGHT, world * 0.5)
		_set_on_buildings("map_size_world", world)
	refresh()

## Picking the mode that's already on turns the overlay off.
func toggle(new_mode: int) -> void:
	set_mode(OverlayData.Mode.NONE if new_mode == mode else new_mode)

func set_mode(new_mode: int) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	_plane.visible = mode != OverlayData.Mode.NONE
	_set_on_buildings("overlay_strength", 1.0 if _plane.visible else 0.0)
	refresh()
	mode_changed.emit(mode)

## Buildings hide the ground beneath them, so they show the heatmap on their own surfaces.
func _set_on_buildings(param: String, value: Variant) -> void:
	BuildingFactory.body_material().set_shader_parameter(param, value)
	BuildingFactory.glass_material().set_shader_parameter(param, value)

func _process(delta: float) -> void:
	_since_refresh += delta
	if _dirty and mode != OverlayData.Mode.NONE and _since_refresh >= REFRESH_SECONDS:
		refresh()

func refresh() -> void:
	_dirty = false
	_since_refresh = 0.0
	if mode == OverlayData.Mode.NONE or not session.has_city():
		return
	var g: Grid = session.state.grid
	var img := Image.create_from_data(g.width, g.height, false, Image.FORMAT_RGBA8, OverlayData.pixels(session.state, mode))
	if _texture == null:
		_texture = ImageTexture.create_from_image(img)
		_material.set_shader_parameter("tiles", _texture)
		_set_on_buildings("overlay_tiles", _texture)
	else:
		_texture.update(img)
