# layer: sim
class_name MapGen
extends RefCounted
## Seeded procedural terrain: one meandering river, one lake, tree clusters.
## Same seed → identical grid on every peer.

const MIN_WATER_FRACTION: float = 0.06
const MAX_WATER_FRACTION: float = 0.11
const CLEAR_RADIUS_FRACTION: float = 0.12  ## keep the map centre fairly tree-free

## A fresh city on a generated map.
static func new_city(seed_value: int, w: int = Defs.MAP_SIZE, h: int = Defs.MAP_SIZE) -> CityState:
	var s := CityState.new()
	s.seed_value = seed_value
	s.grid = generate(seed_value, w, h)
	s.rng_state = Rng.new(seed_value ^ 0x5eed).get_state()
	return s

static func generate(seed_value: int, w: int = Defs.MAP_SIZE, h: int = Defs.MAP_SIZE) -> Grid:
	var g := Grid.new(w, h)
	var rng := Rng.new(seed_value)
	_carve_river(g, rng)
	_carve_lake(g, rng)
	_plant_trees(g, rng)
	return g

static func water_fraction(g: Grid) -> float:
	return float(g.terrain.count(Defs.Terrain.WATER)) / float(g.size())

static func _carve_river(g: Grid, rng: Rng) -> void:
	# River runs along the longer axis direction from one edge to the opposite edge.
	var horizontal: bool = rng.chance(0.5)
	var length: int = g.width if horizontal else g.height
	var span: int = g.height if horizontal else g.width
	var c: float = rng.range_f(0.2, 0.35) * span
	if rng.chance(0.5):
		c = span - c
	var base: float = c
	var vel: float = 0.0
	var half_w: float = rng.range_f(1.8, 2.6)
	for t in length:
		vel = clampf(vel + rng.range_f(-0.25, 0.25) + (base - c) * 0.012, -0.7, 0.7)
		c = clampf(c + vel, 6.0, span - 7.0)
		half_w = clampf(half_w + rng.range_f(-0.15, 0.15), 1.6, 3.2)
		for o in range(int(floor(c - half_w)), int(ceil(c + half_w)) + 1):
			if horizontal:
				_set_water(g, t, o)
			else:
				_set_water(g, o, t)

static func _carve_lake(g: Grid, rng: Rng) -> void:
	# Lake in a corner quadrant; noisy ellipse; grown until min water fraction met.
	var cx: float = rng.range_f(0.18, 0.32) * g.width
	var cy: float = rng.range_f(0.18, 0.32) * g.height
	if rng.chance(0.5):
		cx = g.width - cx
	if rng.chance(0.5):
		cy = g.height - cy
	var rx: float = rng.range_f(7.0, 11.0)
	var ry: float = rx * rng.range_f(0.65, 1.0)
	var harmonics: Array[float] = []
	for i in 6:
		harmonics.append(rng.range_f(-0.12, 0.12))
	var phase: float = rng.range_f(0.0, TAU)
	while true:
		_fill_blob(g, cx, cy, rx, ry, harmonics, phase)
		if water_fraction(g) >= MIN_WATER_FRACTION or rx > g.width * 0.25:
			break
		rx += 1.0
		ry += 0.8

static func _fill_blob(g: Grid, cx: float, cy: float, rx: float, ry: float,
		harmonics: Array[float], phase: float) -> void:
	var r: int = int(ceil(maxf(rx, ry) * 1.3))
	for y in range(int(cy) - r, int(cy) + r + 1):
		for x in range(int(cx) - r, int(cx) + r + 1):
			if not g.in_bounds(x, y):
				continue
			var dx: float = (x + 0.5 - cx) / rx
			var dy: float = (y + 0.5 - cy) / ry
			var ang: float = atan2(dy, dx)
			var wobble: float = 1.0
			for k in harmonics.size():
				wobble += harmonics[k] * sin(ang * (k + 2) + phase * (k + 1))
			if dx * dx + dy * dy <= wobble * wobble:
				_set_water(g, x, y)

static func _plant_trees(g: Grid, rng: Rng) -> void:
	var center := Vector2(g.width * 0.5, g.height * 0.5)
	var clear_r: float = minf(g.width, g.height) * CLEAR_RADIUS_FRACTION
	var clusters: int = int(g.size() / 300.0)
	for i in clusters:
		var cx: float = rng.range_f(0.0, g.width)
		var cy: float = rng.range_f(0.0, g.height)
		var rad: float = rng.range_f(2.5, 7.0)
		var density: float = rng.range_f(0.45, 0.85)
		var ir: int = int(ceil(rad))
		for y in range(int(cy) - ir, int(cy) + ir + 1):
			for x in range(int(cx) - ir, int(cx) + ir + 1):
				if not g.in_bounds(x, y) or g.get_terrain(x, y) != Defs.Terrain.GRASS:
					continue
				var d: float = Vector2(x + 0.5 - cx, y + 0.5 - cy).length() / rad
				if d > 1.0:
					continue
				var p: float = density * (1.0 - d * d)
				if Vector2(x + 0.5, y + 0.5).distance_to(center) < clear_r:
					p *= 0.15
				if rng.chance(p):
					g.set_terrain(x, y, Defs.Terrain.TREES)

static func _set_water(g: Grid, x: int, y: int) -> void:
	if g.in_bounds(x, y):
		g.set_terrain(x, y, Defs.Terrain.WATER)
