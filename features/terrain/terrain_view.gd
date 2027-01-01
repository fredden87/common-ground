class_name TerrainView
extends Node3D
## Draws the ground/water surface and trees from the Grid. Water never changes after map
## generation, so the data texture is built once per city; trees are re-instanced only
## when a changed rect really touched one.

const TREE_VARIANTS: int = 3
const OUTER_PLANE_FACTOR: float = 5.0
const SHORE_DISTANCE_TILES: int = 6
const USAGE_REFRESH_SECONDS: float = 1.0

var _ground: MeshInstance3D
var _material: ShaderMaterial
var _trees: Array[MultiMeshInstance3D] = []
var _snapshot := PackedByteArray()
var _trees_dirty: bool = false
var _foliage: ShaderMaterial
var _far_view: bool = false
var _usage: ImageTexture = null
var _usage_dirty: bool = false
var _since_usage: float = 0.0

func _ready() -> void:
	add_to_group(ViewGroups.FAR_LISTENERS)
	_build_nodes()
	GameSession.city_changed.connect(_on_city_changed)
	GameSession.tiles_changed.connect(_on_tiles_changed)

func set_grid_visible(on: bool) -> void:
	_material.set_shader_parameter("show_grid", on)

func _build_nodes() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load("res://features/terrain/terrain.gdshader")
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * world * OUTER_PLANE_FACTOR
	_ground = MeshInstance3D.new()
	_ground.mesh = plane
	_ground.position = Vector3(world * 0.5, 0.0, world * 0.5)
	_ground.material_override = _material
	_ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ground)
	_foliage = ShaderMaterial.new()
	_foliage.shader = load("res://features/terrain/foliage.gdshader")
	for v in TREE_VARIANTS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = tree_mesh(v)
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = _foliage
		add_child(inst)
		_trees.append(inst)

func _on_city_changed() -> void:
	var g: Grid = GameSession.state.grid
	var world: float = g.width * Defs.TILE_SIZE
	_material.set_shader_parameter("map_data", ImageTexture.create_from_image(map_image(g)))
	_material.set_shader_parameter("map_size_world", world)
	_material.set_shader_parameter("tile_size", Defs.TILE_SIZE)
	_usage = ImageTexture.create_from_image(usage_image(g))
	_material.set_shader_parameter("usage_map", _usage)
	_rebuild_trees()

func _on_tiles_changed(rect: Rect2i) -> void:
	if not _trees_dirty and trees_differ(_snapshot, GameSession.state.grid, rect):
		_trees_dirty = true
	_usage_dirty = true

func _process(delta: float) -> void:
	if _trees_dirty:
		_rebuild_trees()
	_since_usage += delta
	if _usage_dirty and _usage != null and _since_usage >= USAGE_REFRESH_SECONDS:
		_since_usage = 0.0
		_usage_dirty = false
		_usage.update(usage_image(GameSession.state.grid))

## Simple tree shapes while zoomed far out, where the layers can't be told apart anyway.
func set_far_view(on: bool) -> void:
	_far_view = on
	for v in TREE_VARIANTS:
		_trees[v].multimesh.mesh = tree_mesh(v, on)

func _rebuild_trees() -> void:
	_trees_dirty = false
	var g: Grid = GameSession.state.grid
	_snapshot = g.terrain.duplicate()
	var data := tree_instances(g, GameSession.state.seed_value)
	for v in TREE_VARIANTS:
		var mm: MultiMesh = _trees[v].multimesh
		var xforms: Array = data[v]["xforms"]
		var colors: PackedColorArray = data[v]["colors"]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			mm.set_instance_color(i, colors[i])

# --- Pure data (unit-tested) ------------------------------------------------------
## RG8, one pixel per tile: R = 255 on water, G = distance from shore (0..255).
static func map_image(g: Grid) -> Image:
	var data := PackedByteArray(); data.resize(g.size() * 2)
	var dist := shore_distance(g)
	for i in g.size():
		data[i * 2] = 255 if g.terrain[i] == Defs.Terrain.WATER else 0
		data[i * 2 + 1] = mini(dist[i] * 255 / SHORE_DISTANCE_TILES, 255)
	return Image.create_from_data(g.width, g.height, false, Image.FORMAT_RG8, data)

## R8, one pixel per tile: 255 where something is built, which wears the ground around it.
static func usage_image(g: Grid) -> Image:
	var data := PackedByteArray(); data.resize(g.size())
	for i in g.size():
		data[i] = 255 if g.net[i] != Defs.Net.NONE or g.building[i] != 0 else 0
	return Image.create_from_data(g.width, g.height, false, Image.FORMAT_R8, data)

## For water tiles: orthogonal steps to the nearest land (capped); 0 on land.
static func shore_distance(g: Grid) -> PackedInt32Array:
	var dist := PackedInt32Array(); dist.resize(g.size())
	var frontier := PackedInt32Array()
	for i in g.size():
		if g.terrain[i] != Defs.Terrain.WATER:
			frontier.append(i)
	var seen := PackedByteArray(); seen.resize(g.size())
	for i in frontier:
		seen[i] = 1
	var step := 0
	while not frontier.is_empty() and step < SHORE_DISTANCE_TILES:
		step += 1
		var next := PackedInt32Array()
		for i in frontier:
			for p in g.neighbours4(i % g.width, i / g.width):
				var j := g.idx(p.x, p.y)
				if seen[j] == 0:
					seen[j] = 1
					dist[j] = step
					next.append(j)
		frontier = next
	for i in g.size():  # anything the capped search never reached is deep water
		if seen[i] == 0:
			dist[i] = SHORE_DISTANCE_TILES
	return dist

## True if tree presence differs from `snapshot` anywhere inside rect.
static func trees_differ(snapshot: PackedByteArray, g: Grid, rect: Rect2i) -> bool:
	if snapshot.size() != g.size():
		return true
	var r := g.clip(rect)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := g.idx(x, y)
			if (snapshot[i] == Defs.Terrain.TREES) != (g.terrain[i] == Defs.Terrain.TREES):
				return true
	return false

## One {xforms: Array, colors: PackedColorArray} per variant. Stable per city seed + tile,
## so a tree doesn't jump when its neighbour is cleared.
static func tree_instances(g: Grid, city_seed: int) -> Array:
	var out: Array = []
	for v in TREE_VARIANTS:
		out.append({"xforms": [], "colors": PackedColorArray()})
	var rng := RandomNumberGenerator.new()
	for i in g.size():
		if g.terrain[i] != Defs.Terrain.TREES:
			continue
		rng.seed = hash(Vector2i(city_seed, i))
		var p := g.pos(i)
		for t in rng.randi_range(2, 3):
			var v: int = rng.randi_range(0, TREE_VARIANTS - 1)
			var s: float = rng.randf_range(0.75, 1.3)
			var pos := Vector3((p.x + rng.randf_range(0.1, 0.9)) * Defs.TILE_SIZE, 0.0,
				(p.y + rng.randf_range(0.1, 0.9)) * Defs.TILE_SIZE)
			var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.2), s))
			out[v]["xforms"].append(Transform3D(b, pos))
			var tint: float = rng.randf_range(0.82, 1.15)
			out[v]["colors"].append(Color(tint * rng.randf_range(0.95, 1.08), tint, tint * 0.95))
	return out

## 0 = conifer, 1 = round broadleaf, 2 = slim poplar. Trunk at the origin, Y up.
## Cached: `far` meshes are one simple shape for the zoomed-out view.
static var _tree_cache: Dictionary = {}

static func tree_mesh(variant: int, far: bool = false) -> ArrayMesh:
	var key := Vector2i(variant, 1 if far else 0)
	if not _tree_cache.has(key):
		_tree_cache[key] = _far_tree(variant) if far else _layered_tree(variant)
	return _tree_cache[key]

static func _far_tree(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match variant:
		0: MeshUtil.add(st, MeshUtil.cone(1.45, 6.0, 5), Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 0.0)), Color(0.2, 0.39, 0.27))
		1: MeshUtil.add(st, MeshUtil.blob(1.9, 3.6, 6, 3), Transform3D(Basis.IDENTITY, Vector3(0.0, 3.0, 0.0)), Color(0.36, 0.53, 0.21))
		_: MeshUtil.add(st, MeshUtil.blob(0.95, 5.6, 5, 3), Transform3D(Basis.IDENTITY, Vector3(0.0, 3.5, 0.0)), Color(0.5, 0.56, 0.21))
	return st.commit()

static func _layered_tree(variant: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := Color(0.36, 0.26, 0.18)
	var at := func(y: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(0.0, y, 0.0))
	match variant:
		0:
			var pine := Color(0.17, 0.36, 0.25)
			MeshUtil.add(st, MeshUtil.cylinder(0.16, 1.0), at.call(0.5), trunk)
			MeshUtil.add(st, MeshUtil.cone(1.45, 2.6), at.call(2.0), pine)
			MeshUtil.add(st, MeshUtil.cone(1.15, 2.3), at.call(3.5), pine.lightened(0.07))
			MeshUtil.add(st, MeshUtil.cone(0.8, 2.0), at.call(4.9), pine.lightened(0.14))
			MeshUtil.add(st, MeshUtil.cone(0.46, 1.4), at.call(6.1), pine.lightened(0.22))
		1:
			var leaf := Color(0.33, 0.50, 0.19)
			MeshUtil.add(st, MeshUtil.cylinder(0.2, 1.8), at.call(0.9), trunk)
			MeshUtil.add(st, MeshUtil.blob(1.7, 3.0), at.call(3.1), leaf)
			var side := Transform3D(Basis.IDENTITY, Vector3(0.8, 2.5, 0.45))
			MeshUtil.add(st, MeshUtil.blob(1.05, 1.9), side, leaf.lightened(0.1))
			var other := Transform3D(Basis.IDENTITY, Vector3(-0.85, 2.8, -0.4))
			MeshUtil.add(st, MeshUtil.blob(1.15, 2.0), other, leaf.darkened(0.08))
			MeshUtil.add(st, MeshUtil.blob(0.95, 1.5), at.call(4.3), leaf.lightened(0.18))
		_:
			var gold := Color(0.50, 0.56, 0.21)
			MeshUtil.add(st, MeshUtil.cylinder(0.14, 1.4), at.call(0.7), trunk)
			MeshUtil.add(st, MeshUtil.blob(0.95, 5.2, 8, 5), at.call(3.7), gold)
			MeshUtil.add(st, MeshUtil.blob(0.66, 3.0, 7, 4), at.call(5.3), gold.lightened(0.14))
	return st.commit()
