class_name BuildingFactory
extends RefCounted
## Procedural building meshes, cached by (type, level, variant). Grown buildings live here;
## placed ones are in BuildingsPlaced. Meshes are centred on their footprint at Y = 0.

const VARIANTS: int = 4
const LOT: float = Defs.TILE_SIZE - 0.7  ## widest a 1×1 building gets

const WALLS_R: Array[Color] = [Color("f0e6d2"), Color("e8d5bd"), Color("f3ece0"), Color("dcc9b0")]
const ROOFS_R: Array[Color] = [Color("b5553a"), Color("a64a35"), Color("c2694a"), Color("8f4436")]
const WALLS_C: Array[Color] = [Color("a9c6dc"), Color("8fb2cf"), Color("c3d7e5"), Color("7da1c2")]
const WALLS_I: Array[Color] = [Color("a8a49a"), Color("bfa36a"), Color("918f8a"), Color("c7b184")]
const GLASS := Color("2d4257")
const GLASS_TOWER := Color("4f8fb8")
const ROOF_FLAT := Color("6d6a66")
const CHIMNEY := Color("8a5a48")

static var _cache: Dictionary = {}
static var _body_mat: ShaderMaterial = null
static var _glass_mat: ShaderMaterial = null

static func body_material() -> ShaderMaterial:
	if _body_mat == null:
		_body_mat = ShaderMaterial.new()
		_body_mat.shader = load("res://shaders/building_body.gdshader")
	return _body_mat

## Shared by every building, so one parameter lights the whole city at night.
static func glass_material() -> ShaderMaterial:
	if _glass_mat == null:
		_glass_mat = ShaderMaterial.new()
		_glass_mat.shader = load("res://shaders/window.gdshader")
	return _glass_mat

static func mesh_for(btype: int, level: int, variant: int) -> ArrayMesh:
	var v: int = posmod(variant, VARIANTS)
	var key := Vector3i(btype, level, v)
	if not _cache.has(key):
		_cache[key] = _build(btype, level, v)
	return _cache[key]

static func _build(btype: int, level: int, variant: int) -> ArrayMesh:
	var p := BuildingParts.new(hash(Vector3i(btype, level, variant)))
	match btype:
		Defs.BType.RES: _residential(p, level, variant)
		Defs.BType.COM: _commercial(p, level, variant)
		Defs.BType.IND: _industrial(p, level, variant)
		_: BuildingsPlaced.build(p, btype)
	return p.commit(body_material(), glass_material())

static func _residential(p: BuildingParts, level: int, v: int) -> void:
	var wall: Color = WALLS_R[v]
	var roof: Color = ROOFS_R[v]
	match level:
		1:
			var w: float = p.rng.randf_range(2.3, LOT)
			var d: float = p.rng.randf_range(2.1, 2.7)
			var h: float = p.rng.randf_range(2.3, 2.9)
			p.box(Vector2.ZERO, 0.0, Vector3(w, h, d), wall)
			p.windows(Vector2.ZERO, 0.0, Vector3(w, h, d), 1, 2, GLASS)
			p.gable(Vector2.ZERO, h, w, d, 1.3, roof, wall)
		2:
			var size := Vector3(p.rng.randf_range(2.6, LOT), p.rng.randf_range(5.6, 7.0), p.rng.randf_range(2.5, 3.0))
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 0.0, size, 2, 3, GLASS)
			if v % 2 == 0:
				p.gable(Vector2.ZERO, size.y, size.x, size.z, 1.2, roof, wall)
			else:
				p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.15, 0.3, size.z + 0.15), roof)
		_:
			var floors: int = p.rng.randi_range(5, 7)
			var size := Vector3(LOT, floors * 2.8, p.rng.randf_range(2.9, LOT))
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 0.0, size, floors, 3, GLASS)
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.12, 0.35, size.z + 0.12), roof)
			p.box(Vector2(0.5, 0.2), size.y + 0.35, Vector3(1.0, 1.1, 1.0), ROOF_FLAT)

static func _commercial(p: BuildingParts, level: int, v: int) -> void:
	var wall: Color = WALLS_C[v]
	match level:
		1:
			var size := Vector3(LOT, p.rng.randf_range(3.0, 3.8), p.rng.randf_range(2.6, LOT))
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 0.0, size, 1, 3, GLASS, 0.9)
			var awning: Color = [Color("d9654b"), Color("e3b23c"), Color("4c9f8a"), Color("f0ede4")][v]
			p.box(Vector2.ZERO, size.y * 0.72, Vector3(size.x + 0.5, 0.18, size.z + 0.5), awning)
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.1, 0.3, size.z + 0.1), ROOF_FLAT)
		2:
			var floors: int = p.rng.randi_range(3, 5)
			var size := Vector3(LOT, floors * 3.1, LOT)
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 0.0, size, floors, 3, GLASS, 0.75)
			p.box(Vector2.ZERO, size.y, Vector3(size.x * 0.6, 1.0, size.z * 0.6), ROOF_FLAT)
		_:
			p.window_fill = 0.9
			var floors: int = p.rng.randi_range(7, 10)
			var lower := Vector3(LOT, floors * 2.4, LOT)
			p.box(Vector2.ZERO, 0.0, lower, wall)
			p.windows(Vector2.ZERO, 0.0, lower, floors, 5, GLASS_TOWER, 0.7)
			var extra: int = p.rng.randi_range(3, 5)
			var upper := Vector3(LOT * 0.68, extra * 2.4, LOT * 0.68)
			p.box(Vector2.ZERO, lower.y, upper, wall)
			p.windows(Vector2.ZERO, lower.y, upper, extra, 4, GLASS_TOWER, 0.7)
			p.cylinder(Vector2.ZERO, lower.y + upper.y, 0.09, 0.03, 3.2, ROOF_FLAT, 5)

static func _industrial(p: BuildingParts, level: int, v: int) -> void:
	var wall: Color = WALLS_I[v]
	var roof: Color = wall.darkened(0.3)
	match level:
		1:
			var size := Vector3(LOT, p.rng.randf_range(2.6, 3.2), p.rng.randf_range(2.6, LOT))
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 0.8, Vector3(size.x, size.y * 0.5, size.z), 1, 2, GLASS, 0.3)
			p.gable(Vector2.ZERO, size.y, size.x, size.z, 0.8, roof, wall, 0.08)
		2:
			var size := Vector3(LOT, 4.2, LOT)
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 1.2, Vector3(size.x, 2.0, size.z), 1, 3, GLASS, 0.4)
			for i in 2:  # sawtooth roof
				p.gable(Vector2(0.0, -0.75 + i * 1.5), size.y, size.x, 1.4, 0.9, roof, wall, 0.0)
			p.cylinder(Vector2(1.1, 1.1), size.y, 0.32, 0.24, 4.0, CHIMNEY)
		_:
			var size := Vector3(LOT, 6.2, LOT)
			p.box(Vector2.ZERO, 0.0, size, wall)
			p.windows(Vector2.ZERO, 1.6, Vector3(size.x, 3.2, size.z), 2, 4, GLASS, 0.5)
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.1, 0.3, size.z + 0.1), roof)
			p.cylinder(Vector2(1.05, 1.05), size.y + 0.3, 0.38, 0.28, 6.5, CHIMNEY)
			p.cylinder(Vector2(0.15, 1.05), size.y + 0.3, 0.3, 0.22, 5.0, CHIMNEY)
			p.cylinder(Vector2(-0.8, -0.7), size.y + 0.3, 0.75, 0.75, 1.5, Color("c9c5ba"))
