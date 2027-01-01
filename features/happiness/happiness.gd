# layer: sim
class_name Happiness
extends RefCounted
## Service coverage, pollution and land value layers, and per-building happiness.

const COVER_BONUS: Dictionary = {
	Defs.Cover.POLICE: 8, Defs.Cover.FIRE: 6, Defs.Cover.CLINIC: 8, Defs.Cover.SCHOOL: 8, Defs.Cover.PARK: 10,
}
const HAPPINESS_TAX_PER_POINT: int = 2   ## −2 per tax % above default (+2 per % below)
const POLLUTION_HAPPINESS_DIV: int = 4   ## happiness −= pollution / DIV (halved for IND)
## Pollution emitted at source; falls off linearly to 0 at radius.
const POLLUTION_IND_PER_LEVEL: int = 30
const POLLUTION_IND_RADIUS: int = 6
const POLLUTION_PLANT: int = 120
const POLLUTION_PLANT_RADIUS: int = 9
const LAND_BASE: int = 30
const LAND_PARK_BONUS: int = 25
const LAND_COM_BONUS: int = 3            ## per commercial building within LAND_COM_RADIUS
const LAND_COM_RADIUS: int = 4
const LAND_COM_MAX: int = 15
const LAND_WATER_BONUS: int = 15         ## within LAND_WATER_RADIUS of water
const LAND_WATER_RADIUS: int = 3
const LAND_COVER_BONUS: int = 4          ## per service type covering the tile
const LAND_POLLUTION_DIV: int = 3

static var _water_cache_grid: Grid = null
static var _water_cache := PackedByteArray()
static var _EMPTY8 := PackedByteArray()
static var _EMPTY32 := PackedInt32Array()
## popcount of the 4 service bits (police/fire/clinic/school).
const _SERVICE_BITS_COUNT: Array[int] = [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4]

## Rebuild state.coverage / pollution / land_value from buildings.
static func compute_layers(state: CityState) -> void:
	var g := state.grid
	var n := g.size()
	state.coverage = PackedByteArray(); state.coverage.resize(n)
	var pol := PackedInt32Array(); pol.resize(n)
	var com := PackedInt32Array(); com.resize(n)
	for b in state.buildings.values():
		var t: int = int(b["type"])
		var c := _center(b)
		if Defs.SERVICE_COVER.has(t):
			# Parks work without power; other services need it.
			if t == Defs.BType.PARK or g.is_powered(int(b["x"]), int(b["y"])):
				_stamp_cover(g, state.coverage, c, Defs.SERVICE_RADIUS[t], Defs.SERVICE_COVER[t])
		elif t == Defs.BType.IND and int(b["abandoned"]) == 0:
			_stamp_falloff(g, pol, c, POLLUTION_IND_RADIUS, POLLUTION_IND_PER_LEVEL * int(b["level"]))
		elif t == Defs.BType.POWER_PLANT:
			_stamp_falloff(g, pol, c, POLLUTION_PLANT_RADIUS, POLLUTION_PLANT)
		if t == Defs.BType.COM and int(b["abandoned"]) == 0:
			_stamp_cover_count(g, com, c, LAND_COM_RADIUS)
	var pb := PackedByteArray(); pb.resize(n)
	for i in n:
		if pol[i] != 0:
			pb[i] = mini(pol[i], 255)
	state.pollution = pb
	_compute_land_value(state, com)

static func _center(b: Dictionary) -> Vector2:
	return Vector2(int(b["x"]) + int(b["w"]) * 0.5, int(b["y"]) + int(b["h"]) * 0.5)

## Disc stamping, inlined per mode for speed. mode 0: OR `value` bits into layer8;
## 1: add linear falloff of `value` into layer32; 2: add 1 into layer32.
static func _stamp(g: Grid, c: Vector2, radius: int, mode: int, value: int,
		layer8: PackedByteArray, layer32: PackedInt32Array) -> void:
	var r2: float = radius * radius
	var inv: float = 1.0 / (radius + 1.0)
	var w: int = g.width
	var x0: int = maxi(int(c.x) - radius - 1, 0)
	var x1: int = mini(int(c.x) + radius + 1, g.width)
	for y in range(maxi(int(c.y) - radius - 1, 0), mini(int(c.y) + radius + 1, g.height)):
		var dy: float = y + 0.5 - c.y
		for x in range(x0, x1):
			var dx: float = x + 0.5 - c.x
			var d2: float = dx * dx + dy * dy
			if d2 > r2:
				continue
			var i: int = y * w + x
			if mode == 0:
				layer8[i] = layer8[i] | value
			elif mode == 1:
				layer32[i] += int(value * (1.0 - sqrt(d2) * inv))
			else:
				layer32[i] += 1

static func _stamp_cover(g: Grid, layer: PackedByteArray, c: Vector2, radius: int, bit: int) -> void:
	_stamp(g, c, radius, 0, bit, layer, _EMPTY32)

static func _stamp_falloff(g: Grid, layer: PackedInt32Array, c: Vector2, radius: int, amount: int) -> void:
	_stamp(g, c, radius, 1, amount, _EMPTY8, layer)

static func _stamp_cover_count(g: Grid, layer: PackedInt32Array, c: Vector2, radius: int) -> void:
	_stamp(g, c, radius, 2, 0, _EMPTY8, layer)

## Tiles within LAND_WATER_RADIUS (Chebyshev) of water. Water never changes after mapgen,
## so this is cached per grid instance.
static func _near_water(g: Grid) -> PackedByteArray:
	if _water_cache_grid == g and _water_cache.size() == g.size():
		return _water_cache
	var n := g.size()
	var near := PackedByteArray(); near.resize(n)
	var wr: int = LAND_WATER_RADIUS
	for i in n:
		if g.terrain[i] != Defs.Terrain.WATER:
			continue
		var p := g.pos(i)
		for y in range(maxi(p.y - wr, 0), mini(p.y + wr + 1, g.height)):
			for x in range(maxi(p.x - wr, 0), mini(p.x + wr + 1, g.width)):
				near[y * g.width + x] = 1
	_water_cache_grid = g
	_water_cache = near
	return near

static func _compute_land_value(state: CityState, com: PackedInt32Array) -> void:
	var g := state.grid
	var n := g.size()
	var near_water := _near_water(g)
	var cov_layer := state.coverage
	var pol_layer := state.pollution
	var terr := g.terrain
	state.land_value = PackedByteArray(); state.land_value.resize(n)
	var lv := state.land_value
	for i in n:
		var cov: int = cov_layer[i]
		var v: int = LAND_BASE
		if cov != 0:
			if cov & Defs.Cover.PARK:
				v += LAND_PARK_BONUS
			v += _SERVICE_BITS_COUNT[cov & 15] * LAND_COVER_BONUS
		if com[i] != 0:
			v += mini(com[i] * LAND_COM_BONUS, LAND_COM_MAX)
		if near_water[i] != 0 and terr[i] != Defs.Terrain.WATER:
			v += LAND_WATER_BONUS
		v -= pol_layer[i] / LAND_POLLUTION_DIV
		lv[i] = clampi(v, 0, 100)
	state.land_value = lv

## Happiness of one grown building from the current layers.
static func building_happiness(state: CityState, b: Dictionary) -> int:
	var g := state.grid
	var x: int = int(b["x"])
	var y: int = int(b["y"])
	var i := g.idx(x, y)
	var h: int = Defs.HAPPINESS_BASE
	var cov: int = state.coverage[i]
	for bit in COVER_BONUS:
		if cov & bit:
			h += COVER_BONUS[bit]
	var pdiv: int = POLLUTION_HAPPINESS_DIV * (2 if int(b["type"]) == Defs.BType.IND else 1)
	h -= state.pollution[i] / pdiv
	h -= (state.tax_rate - Defs.DEFAULT_TAX_RATE) * HAPPINESS_TAX_PER_POINT
	if not g.is_powered(x, y):
		h -= Defs.HAPPINESS_NO_POWER
	if not g.is_watered(x, y):
		h -= Defs.HAPPINESS_NO_WATER
	return clampi(h, 0, 100)

## The same sum as building_happiness, itemised for the info panel: [[label, delta], ...]
## in a fixed order, omitting items that contribute nothing.
static func breakdown(state: CityState, b: Dictionary) -> Array:
	var g := state.grid
	var x: int = int(b["x"])
	var y: int = int(b["y"])
	var i := g.idx(x, y)
	var cov: int = state.coverage[i]
	var pdiv: int = POLLUTION_HAPPINESS_DIV * (2 if int(b["type"]) == Defs.BType.IND else 1)
	var items: Array = [
		["Base", Defs.HAPPINESS_BASE],
		["Police", COVER_BONUS[Defs.Cover.POLICE] if cov & Defs.Cover.POLICE else 0],
		["Fire", COVER_BONUS[Defs.Cover.FIRE] if cov & Defs.Cover.FIRE else 0],
		["Clinic", COVER_BONUS[Defs.Cover.CLINIC] if cov & Defs.Cover.CLINIC else 0],
		["School", COVER_BONUS[Defs.Cover.SCHOOL] if cov & Defs.Cover.SCHOOL else 0],
		["Park", COVER_BONUS[Defs.Cover.PARK] if cov & Defs.Cover.PARK else 0],
		["Pollution", -(state.pollution[i] / pdiv)],
		["Taxes", -(state.tax_rate - Defs.DEFAULT_TAX_RATE) * HAPPINESS_TAX_PER_POINT],
		["No power", -Defs.HAPPINESS_NO_POWER if not g.is_powered(x, y) else 0],
		["No water", -Defs.HAPPINESS_NO_WATER if not g.is_watered(x, y) else 0],
	]
	return items.filter(func(item: Array) -> bool: return item[1] != 0)

## Recompute layers and every grown building's happiness. Returns ids that changed.
## Also writes stats["happiness"] (average over occupied grown buildings).
static func update(state: CityState) -> Array[int]:
	compute_layers(state)
	var changed: Array[int] = []
	var total := 0
	var count := 0
	for id in state.buildings:
		var b: Dictionary = state.buildings[id]
		if not Defs.is_grown(int(b["type"])):
			continue
		var h := building_happiness(state, b)
		if h != int(b["happiness"]):
			b["happiness"] = h
			changed.append(id)
		if int(b["abandoned"]) == 0:
			total += h
			count += 1
	state.stats["happiness"] = total / count if count > 0 else 0
	return changed
