class_name Houses
extends RefCounted
## Detailed low-rise homes on a fenced yard. Six plans, each one or two storeys, all
## centred on the tile with the yard's open side at +Z.

const LAWN := Color("4c7a2c")
const HEDGE := Color("35592a")
const SHRUBS: Array[Color] = [Color("c98a2e"), Color("3f7034"), Color("b5642c"), Color("5a8a3a")]
const PLINTH := Color("8b8378")
const TRIM := Color("f7f3ea")
const PAVING := Color("c4b9a3")
const COPING := Color("e6e1d4")
const POOL := Color("2fa8c4")
const SOLAR := Color("1d2c47")
const FLAT_ROOF := Color("d9c98f")
const CHIMNEY := Color("8a5a48")
const YARD: float = Defs.TILE_SIZE - 0.16  ## yards almost touch, leaving a seam of terrain
const HEDGE_W: float = 0.16
const HEDGE_H: float = 0.34
const WINDOW_FILL: float = 0.42

static func build(p: BuildingParts, floors: int, v: int, wall: Color, roof: Color, glass: Color) -> void:
	p.window_fill = WINDOW_FILL
	_yard(p, v)
	var h: float = p.rng.randf_range(2.3, 2.7) * floors
	match v:
		0: _hip_house(p, h, floors, wall, roof, glass)
		1: _ell_house(p, h, floors, wall, roof, glass)
		2: _modern_house(p, h, floors, wall, glass)
		3: _gable_house(p, h, floors, wall, roof, glass)
		4: _cottage(p, h, floors, wall, roof, glass)
		_: _bungalow(p, h, floors, wall, roof, glass)

## Mown lawn with a hedge on three sides and shrubs in two corners. Grown buildings get a
## seed-based quarter turn, so the open side faces a random direction, not always the road.
static func _yard(p: BuildingParts, v: int) -> void:
	var edge: float = (YARD - HEDGE_W) * 0.5
	p.box(Vector2.ZERO, 0.0, Vector3(YARD, 0.05, YARD), LAWN)
	p.box(Vector2(0.0, -edge), 0.0, Vector3(YARD, HEDGE_H, HEDGE_W), HEDGE)
	var side := Vector3(HEDGE_W, HEDGE_H, YARD)
	p.box(Vector2(-edge, 0.0), 0.0, side, HEDGE)
	p.box(Vector2(edge, 0.0), 0.0, side, HEDGE)
	var inner: float = edge - 0.3
	p.blob(Vector2(-inner, -inner), 0.0, 0.3, 0.6, SHRUBS[v % SHRUBS.size()])
	p.blob(Vector2(inner, -inner), 0.0, 0.24, 0.5, SHRUBS[(v + 1) % SHRUBS.size()])
	if p.detail:
		_garden_tree(p, Vector2(-inner + 0.15, inner - 0.5), v)

## A small tree near the road side of the yard.
static func _garden_tree(p: BuildingParts, at: Vector2, v: int) -> void:
	p.cylinder(at, 0.0, 0.05, 0.04, 0.9, Color("5c4331"), 5)
	p.blob(at, 0.75, 0.42, 1.0, SHRUBS[(v + 2) % SHRUBS.size()].darkened(0.12))
	p.blob(at + Vector2(0.18, 0.1), 1.05, 0.26, 0.6, SHRUBS[(v + 1) % SHRUBS.size()])

## Walls with a plinth, windows and a trim course between storeys.
static func _block(p: BuildingParts, at: Vector2, size: Vector3, floors: int, cols: int, wall: Color, glass: Color) -> void:
	p.box(at, 0.0, Vector3(size.x + 0.08, 0.2, size.z + 0.08), PLINTH)
	p.wall(at, 0.0, size, wall, BuildingParts.STYLE_BRICK if int(absf(wall.r) * 100.0) % 3 == 0 else BuildingParts.STYLE_PLASTER)
	p.windows(at, 0.2, Vector3(size.x, size.y - 0.2, size.z), floors, cols, glass)
	var eaves := Vector3(size.x + 0.05, 0.08, size.z + 0.05)
	p.box(at, size.y - 0.08, eaves, TRIM)
	for f in range(1, floors):
		p.box(at, size.y * f / floors, eaves, TRIM)

static func _path(p: BuildingParts, from_z: float, x: float = 0.0) -> void:
	var to_z: float = YARD * 0.5
	p.box(Vector2(x, (from_z + to_z) * 0.5), 0.0, Vector3(0.5, 0.07, to_z - from_z), PAVING)

static func _pool(p: BuildingParts, at: Vector2, size: Vector2) -> void:
	p.box(at, 0.0, Vector3(size.x + 0.16, 0.08, size.y + 0.16), COPING)
	p.box(at, 0.0, Vector3(size.x, 0.1, size.y), POOL)

static func _hip_house(p: BuildingParts, h: float, floors: int, wall: Color, roof: Color, glass: Color) -> void:
	var at := Vector2(0.0, -0.4)
	var size := Vector3(2.8, h, 2.0)
	_block(p, at, size, floors, 3, wall, glass)
	p.hip(at, h, size.x, size.z, 1.05, roof)
	p.box(Vector2(0.75, -0.75), h, Vector3(0.3, 1.2, 0.3), CHIMNEY)
	# Covered entrance.
	var porch_y: float = 2.0
	p.box(Vector2(0.0, 0.85), 0.0, Vector3(1.3, 0.14, 0.6), PAVING)
	for x: float in [-0.55, 0.55]:
		p.box(Vector2(x, 1.05), 0.0, Vector3(0.1, porch_y, 0.1), TRIM)
	p.hip(Vector2(0.0, 0.82), porch_y, 1.3, 0.55, 0.3, roof, 0.06)
	_path(p, 1.1)

static func _ell_house(p: BuildingParts, h: float, floors: int, wall: Color, roof: Color, glass: Color) -> void:
	var main_at := Vector2(-0.3, -0.75)
	var main := Vector3(2.5, h, 1.5)
	var wing_at := Vector2(0.72, 0.3)
	var wing := Vector3(1.3, maxf(h - 0.5, 2.0), 1.6)
	_block(p, main_at, main, floors, 3, wall, glass)
	_block(p, wing_at, wing, floors, 2, wall, glass)
	p.hip(main_at, h, main.x, main.z, 0.95, roof)
	p.hip(wing_at, wing.y, wing.x, wing.z, 0.8, roof)
	_pool(p, Vector2(-0.95, 0.8), Vector2(1.0, 1.0))

static func _modern_house(p: BuildingParts, h: float, floors: int, wall: Color, glass: Color) -> void:
	var at := Vector2(0.0, -0.3)
	var size := Vector3(3.0, h, 2.3)
	_block(p, at, size, floors, 4, wall, glass)
	p.box(at, h, Vector3(size.x + 0.2, 0.12, size.z + 0.2), FLAT_ROOF)
	# Roof parapet.
	var hx: float = size.x * 0.5 + 0.05
	var hz: float = size.z * 0.5 + 0.05
	for z: float in [at.y - hz, at.y + hz]:
		p.box(Vector2(at.x, z), h, Vector3(size.x + 0.2, 0.34, 0.1), TRIM)
	for x: float in [at.x - hx, at.x + hx]:
		p.box(Vector2(x, at.y), h, Vector3(0.1, 0.34, size.z + 0.2), TRIM)
	# Upper pavilion and solar array on the terrace.
	var upper_at := at + Vector2(-0.55, -0.35)
	var upper := Vector3(1.5, 1.5, 1.2)
	p.windows(upper_at, h + 0.12, upper, 1, 2, glass)
	p.wall(upper_at, h + 0.12, upper, wall)
	p.box(upper_at, h + 0.12 + upper.y, Vector3(upper.x + 0.3, 0.1, upper.z + 0.3), TRIM)
	for i in 3:
		p.box(at + Vector2(0.55 + i * 0.32, -0.45), h + 0.14, Vector3(0.26, 0.05, 0.9), SOLAR)
	_path(p, 0.9, 0.9)
	_pool(p, Vector2(-0.8, 1.2), Vector2(1.3, 0.7))

static func _gable_house(p: BuildingParts, h: float, floors: int, wall: Color, roof: Color, glass: Color) -> void:
	var at := Vector2(0.15, -0.45)
	var size := Vector3(2.6, h, 1.9)
	_block(p, at, size, floors, 3, wall, glass)
	p.gable(at, h, size.x, size.z, 1.15, roof, wall)
	p.box(at + Vector2(-0.7, 0.2), h, Vector3(0.28, 1.25, 0.28), CHIMNEY)
	# Timber pergola over a side patio, garden shed opposite.
	var patio := Vector2(0.75, 1.05)
	p.box(patio, 0.0, Vector3(1.5, 0.08, 1.1), PAVING)
	var beam := Color("7a5636")
	for x: float in [-0.6, 0.6]:
		for z: float in [-0.42, 0.42]:
			p.box(patio + Vector2(x, z), 0.0, Vector3(0.08, 1.6, 0.08), beam)
	for i in 6:
		p.box(patio + Vector2(-0.65 + i * 0.26, 0.0), 1.6, Vector3(0.07, 0.07, 1.05), beam)
	p.box(Vector2(-1.3, 1.1), 0.0, Vector3(0.7, 0.9, 0.6), Color("7f9c8a"))
	p.gable(Vector2(-1.3, 1.1), 0.9, 0.7, 0.6, 0.3, roof, Color("7f9c8a"), 0.05)

## Steep-roofed cottage with dormers and a gravel drive.
static func _cottage(p: BuildingParts, h: float, floors: int, wall: Color, roof: Color, glass: Color) -> void:
	var at := Vector2(-0.2, -0.5)
	var size := Vector3(2.5, h, 1.8)
	_block(p, at, size, floors, 3, wall, glass)
	p.gable(at, h, size.x, size.z, 1.5, roof, wall, 0.24)
	if p.detail:
		for x: float in [-0.65, 0.65]:  # dormers on the road-side slope
			var dormer := at + Vector2(x, 0.48)
			p.box(dormer, h + 0.2, Vector3(0.55, 0.55, 0.5), wall, BuildingParts.STYLE_PLASTER)
			p.gable(dormer, h + 0.75, 0.55, 0.5, 0.26, roof, wall, 0.06)
			p.box(dormer + Vector2(0.0, 0.26), h + 0.32, Vector3(0.32, 0.32, 0.02), glass)
	p.box(at + Vector2(0.8, -0.3), h, Vector3(0.3, 1.8, 0.3), CHIMNEY, BuildingParts.STYLE_BRICK)
	p.box(Vector2(1.15, 0.9), 0.0, Vector3(0.95, 0.06, YARD * 0.5 - 0.2), Color("a39a8a"))
	_path(p, 0.45, -0.2)

## Long, low home with an attached garage and a concrete drive.
static func _bungalow(p: BuildingParts, h: float, floors: int, wall: Color, roof: Color, glass: Color) -> void:
	var at := Vector2(-0.45, -0.55)
	var size := Vector3(2.5, h, 1.7)
	_block(p, at, size, floors, 4, wall, glass)
	p.hip(at, h, size.x, size.z, 0.72, roof, 0.3)
	var garage_at := Vector2(1.28, -0.45)
	var garage := Vector3(1.05, 2.05, 1.5)
	p.wall(garage_at, 0.0, garage, wall, BuildingParts.STYLE_PLASTER)
	p.hip(garage_at, garage.y, garage.x, garage.z, 0.42, roof, 0.14)
	p.box(garage_at + Vector2(0.0, 0.76), 0.1, Vector3(0.84, 1.45, 0.03), TRIM)
	p.box(Vector2(1.35, 0.9), 0.0, Vector3(1.0, 0.06, 1.2), PAVING)
	if p.detail:
		BuildingDetails.parked_car(p, Vector2(1.35, 1.0), 0.06, v_colour(p))

static func v_colour(p: BuildingParts) -> Color:
	var cars: Array[Color] = [Color("b63a32"), Color("34689c"), Color("d9d4c8"), Color("2c3138")]
	return cars[p.prop_rng.randi_range(0, cars.size() - 1)]
