class_name BuildingFactory
extends RefCounted
## Procedural building meshes, cached by (type, level, variant, detail). Grown buildings
## live here; placed ones are in BuildingsPlaced. Meshes are centred on their footprint at
## Y = 0. Far meshes keep every silhouette but drop props and half the windows.

const VARIANTS: int = 6
const LOT: float = Defs.TILE_SIZE - 0.7  ## widest a 1×1 building gets

const WALLS_R: Array[Color] = [Color("f0e6d2"), Color("c98d6d"), Color("f3ece0"), Color("dcc9b0"), Color("b7c4b0"), Color("e2c79c")]
const ROOFS_R: Array[Color] = [Color("b5553a"), Color("6d6f78"), Color("c2694a"), Color("8f4436"), Color("54606b"), Color("a86a3f")]
const WALLS_C: Array[Color] = [Color("a9c6dc"), Color("8fb2cf"), Color("c3d7e5"), Color("7da1c2"), Color("b6b4c4"), Color("c8c0ae")]
const WALLS_I: Array[Color] = [Color("a8a49a"), Color("bfa36a"), Color("918f8a"), Color("c7b184"), Color("8fa1a0"), Color("a88a72")]
const AWNINGS: Array[Color] = [Color("d9654b"), Color("e3b23c"), Color("4c9f8a"), Color("f0ede4"), Color("7a68b3"), Color("cf7f3f")]
const R_STYLES: Array[int] = [BuildingParts.STYLE_PLASTER, BuildingParts.STYLE_BRICK, BuildingParts.STYLE_PANEL, BuildingParts.STYLE_BRICK, BuildingParts.STYLE_PLASTER, BuildingParts.STYLE_BRICK]
const GLASS := Color("2d4257")
const GLASS_TOWER := Color("4f8fb8")
const ROOF_FLAT := Color("6d6a66")
const CHIMNEY := Color("8a5a48")
const STRIPE := Color("f4f0e6")

static var _cache: Dictionary = {}
static var _body_mat: ShaderMaterial = null
static var _glass_mat: ShaderMaterial = null

static func body_material() -> ShaderMaterial:
	if _body_mat == null:
		_body_mat = ShaderMaterial.new()
		_body_mat.shader = load("res://features/buildings/building_body.gdshader")
	return _body_mat

## Shared by every building, so one parameter lights the whole city at night.
static func glass_material() -> ShaderMaterial:
	if _glass_mat == null:
		_glass_mat = ShaderMaterial.new()
		_glass_mat.shader = load("res://features/buildings/window.gdshader")
	return _glass_mat

static func mesh_for(btype: int, level: int, variant: int, far: bool = false) -> ArrayMesh:
	var v: int = posmod(variant, VARIANTS)
	var key := Vector4i(btype, level, v, 1 if far else 0)
	if not _cache.has(key):
		_cache[key] = _build(btype, level, v, far)
	return _cache[key]

static func _build(btype: int, level: int, variant: int, far: bool) -> ArrayMesh:
	var p := BuildingParts.new(hash(Vector3i(btype, level, variant)), not far)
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
		1, 2:
			Houses.build(p, level, v, wall, roof, GLASS)
		_:
			BuildingDetails.lot_apartment(p)
			var floors: int = p.rng.randi_range(5, 7)
			var size := Vector3(LOT - 0.3, floors * 2.8, p.rng.randf_range(2.5, LOT - 0.7))
			p.wall(Vector2.ZERO, 0.0, size, wall, R_STYLES[v])
			p.box(Vector2.ZERO, 0.0, Vector3(size.x + 0.08, 0.5, size.z + 0.08), wall.darkened(0.35), BuildingParts.STYLE_PANEL)
			p.windows(Vector2.ZERO, 0.0, size, floors, 3, GLASS)
			BuildingDetails.balconies(p, Vector2.ZERO, size, floors, 3, Color("d8d3c8"))
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.12, 0.2, size.z + 0.12), roof)
			BuildingDetails.parapet(p, Vector2.ZERO, size.y + 0.2, size, wall.darkened(0.1))
			p.box(Vector2(0.5, 0.2), size.y + 0.2, Vector3(1.0, 1.1, 1.0), ROOF_FLAT, BuildingParts.STYLE_PANEL)
			BuildingDetails.roof_tank(p, Vector2(-0.8, -0.3), size.y + 0.2)
			BuildingDetails.ac_units(p, Vector2(0.6, -0.6), size.y + 0.2, Vector2(0.9, 0.4), 2)

static func _commercial(p: BuildingParts, level: int, v: int) -> void:
	var wall: Color = WALLS_C[v]
	BuildingDetails.lot_commercial(p)
	match level:
		1:
			var size := Vector3(LOT - 0.1, p.rng.randf_range(3.0, 3.8), p.rng.randf_range(2.2, LOT - 0.7))
			p.wall(Vector2.ZERO, 0.0, size, wall, BuildingParts.STYLE_PANEL)
			p.windows(Vector2.ZERO, 0.0, size, 1, 3, GLASS, 0.9)
			BuildingDetails.awnings(p, Vector2.ZERO, size, size.y * 0.66, AWNINGS[v], STRIPE)
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.1, 0.16, size.z + 0.1), ROOF_FLAT)
			BuildingDetails.parapet(p, Vector2.ZERO, size.y + 0.16, size, wall.darkened(0.15), 0.26)
			BuildingDetails.sign_board(p, Vector2(0.0, size.z * 0.5 + 0.06), size.y + 0.1, size.x * 0.56, AWNINGS[(v + 2) % AWNINGS.size()])
			BuildingDetails.ac_units(p, Vector2.ZERO, size.y + 0.16, Vector2(size.x * 0.6, size.z * 0.6), 2)
		2:
			var floors: int = p.rng.randi_range(3, 5)
			var size := Vector3(LOT, floors * 3.1, LOT - 0.8)
			p.wall(Vector2.ZERO, 0.0, size, wall, BuildingParts.STYLE_PANEL)
			p.windows(Vector2.ZERO, 0.0, size, floors, 3, GLASS, 0.75)
			BuildingDetails.awnings(p, Vector2.ZERO, size, 2.3, AWNINGS[v], STRIPE)
			BuildingDetails.parapet(p, Vector2.ZERO, size.y, size, wall.darkened(0.15))
			p.box(Vector2.ZERO, size.y, Vector3(size.x * 0.6, 1.0, size.z * 0.6), ROOF_FLAT, BuildingParts.STYLE_PANEL)
			BuildingDetails.ac_units(p, Vector2.ZERO, size.y + 1.0, Vector2(size.x * 0.4, size.z * 0.4), 2)
		_:
			p.window_fill = 0.9
			var floors: int = p.rng.randi_range(7, 10)
			var lower := Vector3(LOT, floors * 2.4, LOT)
			p.wall(Vector2.ZERO, 0.0, lower, wall, BuildingParts.STYLE_PANEL)
			p.box(Vector2.ZERO, 0.0, Vector3(lower.x + 0.12, 3.0, lower.z + 0.12), wall.darkened(0.45), BuildingParts.STYLE_PANEL)
			p.windows(Vector2.ZERO, 0.0, lower, floors, 5, GLASS_TOWER, 0.7)
			BuildingDetails.parapet(p, Vector2.ZERO, lower.y, lower, wall.darkened(0.2), 0.42)
			var extra: int = p.rng.randi_range(3, 5)
			var upper := Vector3(LOT * 0.68, extra * 2.4, LOT * 0.68)
			p.wall(Vector2.ZERO, lower.y, upper, wall, BuildingParts.STYLE_PANEL)
			p.windows(Vector2.ZERO, lower.y, upper, extra, 4, GLASS_TOWER, 0.7)
			BuildingDetails.parapet(p, Vector2.ZERO, lower.y + upper.y, upper, wall.darkened(0.2), 0.34)
			p.cylinder(Vector2.ZERO, lower.y + upper.y, 0.09, 0.03, 3.2, ROOF_FLAT, 5)
			BuildingDetails.ac_units(p, Vector2(1.1, 1.1), lower.y, Vector2(0.5, 0.5), 3)

static func _industrial(p: BuildingParts, level: int, v: int) -> void:
	var wall: Color = WALLS_I[v]
	var roof: Color = wall.darkened(0.3)
	BuildingDetails.lot_industrial(p)
	match level:
		1:
			var size := Vector3(LOT - 0.5, p.rng.randf_range(2.6, 3.2), p.rng.randf_range(2.2, LOT - 0.9))
			p.wall(Vector2.ZERO, 0.0, size, wall, BuildingParts.STYLE_METAL)
			p.windows(Vector2.ZERO, 0.8, Vector3(size.x, size.y * 0.5, size.z), 1, 2, GLASS, 0.3)
			p.box(Vector2(0.0, size.z * 0.5 + 0.015), 0.04, Vector3(1.2, 1.8, 0.03), wall.darkened(0.3))
			p.gable(Vector2.ZERO, size.y, size.x, size.z, 0.8, roof, wall, 0.08)
		2:
			var size := Vector3(LOT - 0.3, 4.2, LOT - 0.3)
			p.wall(Vector2.ZERO, 0.0, size, wall, BuildingParts.STYLE_METAL)
			p.windows(Vector2.ZERO, 1.2, Vector3(size.x, 2.0, size.z), 1, 3, GLASS, 0.4)
			for i in 2:  # sawtooth roof
				p.gable(Vector2(0.0, -0.75 + i * 1.5), size.y, size.x, 1.4, 0.9, roof, wall, 0.0)
			p.cylinder(Vector2(1.1, 1.1), size.y, 0.32, 0.24, 4.0, CHIMNEY)
		_:
			var size := Vector3(LOT - 0.2, 6.2, LOT - 0.2)
			p.wall(Vector2.ZERO, 0.0, size, wall, BuildingParts.STYLE_METAL)
			p.windows(Vector2.ZERO, 1.6, Vector3(size.x, 3.2, size.z), 2, 4, GLASS, 0.5)
			p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.1, 0.3, size.z + 0.1), roof)
			p.cylinder(Vector2(1.05, 1.05), size.y + 0.3, 0.38, 0.28, 6.5, CHIMNEY)
			p.cylinder(Vector2(0.15, 1.05), size.y + 0.3, 0.3, 0.22, 5.0, CHIMNEY)
			p.cylinder(Vector2(-0.8, -0.7), size.y + 0.3, 0.75, 0.75, 1.5, Color("c9c5ba"))
			BuildingDetails.ac_units(p, Vector2(-0.7, 0.8), size.y + 0.3, Vector2(0.6, 0.5), 2)
