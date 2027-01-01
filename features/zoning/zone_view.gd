class_name ZoneView
extends Node3D
## Tints zoned-but-empty tiles, one mesh per chunk. Only land still waiting for a building
## is shown; once something grows on a tile its tint goes away.

const HEIGHT: float = 0.05
const COLORS: Dictionary = {
	Defs.Zone.R: Color(0.62, 1.0, 0.55),
	Defs.Zone.C: Color(0.34, 0.66, 1.0),
	Defs.Zone.I: Color(1.0, 0.82, 0.2),
}

var _chunks: Dictionary = {}  ## Vector2i -> MeshInstance3D
var _snapshot := PackedByteArray()
var _dirty: Dictionary = {}
var _material: ShaderMaterial

func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load("res://features/zoning/zone_tile.gdshader")
	add_to_group(ViewGroups.NIGHT_LISTENERS)
	GameSession.city_changed.connect(_on_city_changed)
	GameSession.tiles_changed.connect(_on_tiles_changed)

func set_night(amount: float) -> void:
	_material.set_shader_parameter("brightness", lerpf(1.0, 0.3, amount))

func _on_city_changed() -> void:
	for inst: MeshInstance3D in _chunks.values():
		inst.queue_free()
	_chunks.clear()
	_dirty.clear()
	var g: Grid = GameSession.state.grid
	_snapshot = overlay_layer(g)
	for cy in range(0, ceili(float(g.height) / Defs.CHUNK_SIZE)):
		for cx in range(0, ceili(float(g.width) / Defs.CHUNK_SIZE)):
			_rebuild(g, Vector2i(cx, cy))

func _on_tiles_changed(rect: Rect2i) -> void:
	for c in changed_chunks(_snapshot, GameSession.state.grid, rect):
		_dirty[c] = true

func _process(_delta: float) -> void:
	if _dirty.is_empty():
		return
	var g: Grid = GameSession.state.grid
	for c: Vector2i in _dirty:
		_rebuild(g, c)
	_dirty.clear()

func _rebuild(g: Grid, chunk: Vector2i) -> void:
	var mesh := build_chunk(g, chunk)
	if mesh == null:
		if _chunks.has(chunk):
			_chunks[chunk].queue_free()
			_chunks.erase(chunk)
		return
	if not _chunks.has(chunk):
		var inst := MeshInstance3D.new()
		inst.material_override = _material
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
		_chunks[chunk] = inst
	_chunks[chunk].mesh = mesh

# --- Pure logic (unit-tested) ----------------------------------------------------------
## Zone to draw on a tile: its zone while empty, otherwise NONE.
static func overlay_at(g: Grid, i: int) -> int:
	return g.zone[i] if g.building[i] == 0 else Defs.Zone.NONE

static func overlay_layer(g: Grid) -> PackedByteArray:
	var out := PackedByteArray(); out.resize(g.size())
	for i in g.size():
		out[i] = overlay_at(g, i)
	return out

## Chunks whose overlay differs from `snapshot` within rect; updates `snapshot` in place.
static func changed_chunks(snapshot: PackedByteArray, g: Grid, rect: Rect2i) -> Array[Vector2i]:
	var out: Dictionary = {}
	var r := g.clip(rect)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := g.idx(x, y)
			var v := overlay_at(g, i)
			if snapshot[i] != v:
				snapshot[i] = v
				out[Vector2i(x, y) / Defs.CHUNK_SIZE] = true
	var chunks: Array[Vector2i] = []
	chunks.assign(out.keys())
	return chunks

## Mesh for one chunk, or null if nothing in it is zoned and empty.
static func build_chunk(g: Grid, chunk: Vector2i) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var any := false
	var x0: int = chunk.x * Defs.CHUNK_SIZE
	var y0: int = chunk.y * Defs.CHUNK_SIZE
	var size: float = Defs.TILE_SIZE
	for y in range(y0, mini(y0 + Defs.CHUNK_SIZE, g.height)):
		for x in range(x0, mini(x0 + Defs.CHUNK_SIZE, g.width)):
			var z := overlay_at(g, g.idx(x, y))
			if z == Defs.Zone.NONE:
				continue
			any = true
			st.set_color(COLORS[z])
			var o := Vector3(x * size, HEIGHT, y * size)
			var corners := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
			for c: Vector2 in corners:
				st.set_uv(c)
				st.add_vertex(o + Vector3(c.x, 0.0, c.y) * size)
	return st.commit() if any else null
