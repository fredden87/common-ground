class_name BuildingDetails
extends RefCounted
## The small things that make a building look lived in: roof clutter, balconies, awnings
## and the ground around it. Base plates always draw; the props are skipped on far meshes.

const CONCRETE := Color("a8a398")
const PAVING := Color("c0b6a3")
const GRAVEL := Color("86807a")
const LAWN := Color("4c7a2c")
const STEEL := Color("8c9095")
const SHRUB := Color("3f7034")
const SOIL := Color("5a4632")
const LOT: float = Defs.TILE_SIZE - 0.16
const CRATE_COLOURS: Array[Color] = [Color("a9743f"), Color("b04a37"), Color("3f6f96"), Color("6a8d4e")]

## Boxy air-conditioners scattered across a flat roof.
static func ac_units(p: BuildingParts, at: Vector2, y: float, area: Vector2, count: int) -> void:
	if not p.detail:
		return
	for i in count:
		var spot := at + Vector2(p.prop_rng.randf_range(-0.5, 0.5) * area.x, p.prop_rng.randf_range(-0.5, 0.5) * area.y)
		p.box(spot, y, Vector3(0.42, 0.3, 0.36), STEEL)
		p.cylinder(spot, y + 0.3, 0.11, 0.11, 0.03, STEEL.darkened(0.45), 7)

## Low wall around a flat roof.
static func parapet(p: BuildingParts, at: Vector2, y: float, size: Vector3, col: Color, height: float = 0.32) -> void:
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	var t: float = 0.1
	p.box(at + Vector2(0.0, -hz), y, Vector3(size.x + t, height, t), col)
	p.box(at + Vector2(0.0, hz), y, Vector3(size.x + t, height, t), col)
	p.box(at + Vector2(-hx, 0.0), y, Vector3(t, height, size.z + t), col)
	p.box(at + Vector2(hx, 0.0), y, Vector3(t, height, size.z + t), col)

## Timber-legged rooftop water tank.
static func roof_tank(p: BuildingParts, at: Vector2, y: float) -> void:
	if not p.detail:
		return
	for o: Vector2 in [Vector2(-0.3, -0.3), Vector2(0.3, -0.3), Vector2(-0.3, 0.3), Vector2(0.3, 0.3)]:
		p.box(at + o, y, Vector3(0.06, 0.6, 0.06), Color("5c4331"))
	p.cylinder(at, y + 0.6, 0.46, 0.46, 0.95, Color("7d5b3f"), 10)
	p.cylinder(at, y + 1.55, 0.5, 0.05, 0.36, Color("5a5a5e"), 10)

## Balcony slabs with railings on the two long faces of a block.
static func balconies(p: BuildingParts, at: Vector2, size: Vector3, floors: int, cols: int, col: Color) -> void:
	if not p.detail:
		return
	var fh: float = size.y / floors
	var cw: float = size.x / cols
	for f in range(1, floors):
		for c in cols:
			var x: float = at.x - size.x * 0.5 + cw * (c + 0.5)
			for side: float in [-1.0, 1.0]:
				var z: float = at.y + side * (size.z * 0.5 + 0.2)
				p.box(Vector2(x, z), fh * f, Vector3(cw * 0.72, 0.07, 0.4), col)
				p.box(Vector2(x, z + side * 0.18), fh * f + 0.07, Vector3(cw * 0.72, 0.42, 0.03), col.darkened(0.25))

## Striped shop awnings along the front and back of a store.
static func awnings(p: BuildingParts, at: Vector2, size: Vector3, y: float, a: Color, b: Color) -> void:
	var stripes: int = 8 if p.detail else 1
	var w: float = size.x * 0.9 / stripes
	for i in stripes:
		var x: float = at.x - size.x * 0.45 + w * (i + 0.5)
		for side: float in [-1.0, 1.0]:
			p.box(Vector2(x, at.y + side * (size.z * 0.5 + 0.3)), y, Vector3(w, 0.1, 0.62), b if i % 2 == 1 else a)

## Sign board above a shop front.
static func sign_board(p: BuildingParts, at: Vector2, y: float, width: float, col: Color) -> void:
	p.box(at, y, Vector3(width, 0.5, 0.08), col)

static func planter(p: BuildingParts, at: Vector2) -> void:
	p.box(at, 0.0, Vector3(0.46, 0.26, 0.46), CONCRETE)
	p.blob(at, 0.22, 0.26, 0.5, SHRUB)

## A run of clipped hedge along X.
static func hedge_row(p: BuildingParts, at: Vector2, length: float) -> void:
	p.box(at, 0.0, Vector3(length, 0.42, 0.28), SHRUB.darkened(0.15))

## A car parked along Z.
static func parked_car(p: BuildingParts, at: Vector2, y: float, col: Color) -> void:
	p.box(at, y + 0.1, Vector3(0.62, 0.26, 1.26), col)
	p.box(at + Vector2(0.0, -0.05), y + 0.36, Vector3(0.54, 0.2, 0.66), Color("24303a"))

## Paved forecourt with planters and a bench.
static func lot_commercial(p: BuildingParts) -> void:
	p.box(Vector2.ZERO, 0.0, Vector3(LOT, 0.05, LOT), PAVING)
	if not p.detail:
		return
	var o: float = LOT * 0.5 - 0.28
	for s: Vector2 in [Vector2(-o, o), Vector2(o, o), Vector2(-o, -o), Vector2(o, -o)]:
		planter(p, s)
	p.box(Vector2(0.0, o + 0.02), 0.0, Vector3(0.7, 0.22, 0.2), Color("7a5636"))

## Gravel yard behind a chain-link fence, with stacked crates and drums.
static func lot_industrial(p: BuildingParts) -> void:
	p.box(Vector2.ZERO, 0.0, Vector3(LOT, 0.04, LOT), GRAVEL)
	if not p.detail:
		return
	var o: float = LOT * 0.5 - 0.06
	var posts: int = 6
	for i in posts:
		var along: float = -o + 2.0 * o * i / float(posts - 1)
		for spot: Vector2 in [Vector2(along, -o), Vector2(-o, along), Vector2(o, along)]:
			p.box(spot, 0.0, Vector3(0.05, 0.8, 0.05), STEEL)
	p.box(Vector2(0.0, -o), 0.72, Vector3(LOT - 0.1, 0.04, 0.03), STEEL)
	p.box(Vector2(-o, 0.0), 0.72, Vector3(0.03, 0.04, LOT - 0.1), STEEL)
	p.box(Vector2(o, 0.0), 0.72, Vector3(0.03, 0.04, LOT - 0.1), STEEL)
	for i in 3:
		var spot := Vector2(-1.2 + i * 0.42, o - 0.32 + p.prop_rng.randf_range(-0.06, 0.06))
		var col: Color = CRATE_COLOURS[p.prop_rng.randi_range(0, CRATE_COLOURS.size() - 1)]
		p.box(spot, 0.04, Vector3(0.36, 0.34, 0.36), col)
	p.cylinder(Vector2(1.45, o - 0.3), 0.04, 0.15, 0.15, 0.42, Color("3f6f96"), 8)
	p.cylinder(Vector2(1.08, o - 0.3), 0.04, 0.15, 0.15, 0.42, Color("b04a37"), 8)

## Lawn, paths and a car or two around a block of flats.
static func lot_apartment(p: BuildingParts) -> void:
	p.box(Vector2.ZERO, 0.0, Vector3(LOT, 0.05, LOT), LAWN)
	if not p.detail:
		return
	var o: float = LOT * 0.5 - 0.22
	p.blob(Vector2(-o, o), 0.03, 0.22, 0.42, SHRUB)
	p.blob(Vector2(o, o), 0.03, 0.26, 0.5, SHRUB.lightened(0.12))
	p.blob(Vector2(o, -o), 0.03, 0.22, 0.42, SHRUB)
	p.blob(Vector2(-o, -o), 0.03, 0.26, 0.5, SHRUB.lightened(0.12))

## Paved grounds with corner planters for a civic building.
static func lot_civic(p: BuildingParts, w: float, d: float) -> void:
	p.box(Vector2.ZERO, 0.0, Vector3(w, 0.07, d), PAVING)
	if not p.detail:
		return
	var ox: float = w * 0.5 - 0.3
	var oz: float = d * 0.5 - 0.3
	for s: Vector2 in [Vector2(-ox, oz), Vector2(ox, oz), Vector2(-ox, -oz), Vector2(ox, -oz)]:
		planter(p, s)
