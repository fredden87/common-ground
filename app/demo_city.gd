class_name DemoCity
extends RefCounted
## Builds a representative grown city for `--demo` screenshots, using the same commands a
## player would. The one shortcut: it starts with enough money to skip the early game.

const SEED: int = 20261108
const START_MONEY: int = 2000000
const DEFAULT_TICKS: int = 360
const BLOCK_W: int = 12
const BLOCK_H: int = 8
const COLS: int = 4
const ROWS: int = 4
const SIDE_MARGIN: int = 4      ## room for power plants beside the grid
const PUMPS: int = 5
const PUMP_SPACING: int = 6
const CIVIC_BLOCK := Vector2i(1, 1)

## Returns {area: Rect2i (tiles), failures: [strings]}. An empty failures list means
## every planned command was accepted.
static func build(session: Node, ticks: int = DEFAULT_TICKS) -> Dictionary:
	session.new_game(SEED)
	var state: CityState = session.state
	state.money = START_MONEY
	var area := find_area(state.grid)
	var failures: Array[String] = []
	if not area.has_area():
		failures.append("No clear land for the demo")
		return {"area": area, "failures": failures}
	_roads(session, area, failures)
	_plants(session, area, failures)
	_pumps(session, area, failures)
	_zones(session, area, failures)
	_run(session, ticks / 2)
	_services(session, area, failures)
	_run(session, ticks - ticks / 2)
	return {"area": area, "failures": failures}

static func _run(session: Node, ticks: int) -> void:
	for i in ticks:
		session.advance(Defs.TICK_SECONDS / maxi(session.state.speed, 1))

static func _submit(session: Node, cmd: Dictionary, failures: Array[String]) -> void:
	var err: String = session.submit(cmd)
	if err != "":
		failures.append("%s: %s" % [str(cmd), err])

## Dry land for the whole grid + plants, as close to water as possible (pumps need a short
## road) and fairly central. Empty rect if the map has no such place.
static func find_area(g: Grid) -> Rect2i:
	var size := Vector2i(BLOCK_W * COLS + 1, BLOCK_H * ROWS + 1)
	var water: Array[Vector2i] = []
	for i in g.size():
		if g.terrain[i] == Defs.Terrain.WATER:
			water.append(g.pos(i))
	var best := Rect2i()
	var best_score: float = INF
	var centre := Vector2(g.width, g.height) * 0.5
	for y in range(2, g.height - size.y - 2, 2):
		for x in range(SIDE_MARGIN + 1, g.width - size.x - SIDE_MARGIN - 1, 2):
			var r := Rect2i(x, y, size.x, size.y)
			var outer := r.grow_individual(SIDE_MARGIN, 1, SIDE_MARGIN, 1)
			var nearest := _nearest_water(outer, water)
			if nearest <= 0:
				continue
			var score: float = nearest * 3.0 + Vector2(r.get_center()).distance_to(centre) * 0.3
			if score < best_score:
				best_score = score
				best = r
	return best

## Distance from rect to the nearest water; 0 if water lies inside it, −1 if no water exists.
static func _nearest_water(r: Rect2i, water: Array[Vector2i]) -> int:
	var best := -1
	for w in water:
		var dx: int = maxi(maxi(r.position.x - w.x, w.x - (r.end.x - 1)), 0)
		var dy: int = maxi(maxi(r.position.y - w.y, w.y - (r.end.y - 1)), 0)
		var d: int = dx + dy
		if d == 0:
			return 0
		if best < 0 or d < best:
			best = d
	return best

static func _roads(session: Node, a: Rect2i, failures: Array[String]) -> void:
	var x1: int = a.end.x - 1
	var y1: int = a.end.y - 1
	for row in ROWS + 1:
		var y: int = a.position.y + row * BLOCK_H
		_submit(session, {"type": Commands.ROAD_LINE, "ax": a.position.x, "ay": y, "bx": x1, "by": y}, failures)
	for col in COLS + 1:
		var x: int = a.position.x + col * BLOCK_W
		_submit(session, {"type": Commands.ROAD_LINE, "ax": x, "ay": a.position.y, "bx": x, "by": y1}, failures)

static func _plants(session: Node, a: Rect2i, failures: Array[String]) -> void:
	for row in ROWS:
		var y: int = a.position.y + 1 + row * BLOCK_H
		for x in [a.position.x - 3, a.end.x]:
			_submit(session, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": x, "y": y}, failures)

## Each pump gets its own short road back to the grid, nearest shoreline spots first.
static func _pumps(session: Node, a: Rect2i, failures: Array[String]) -> void:
	var g: Grid = session.state.grid
	var spots := pump_spots(g, a)
	var placed: Array[Vector2i] = []
	for spot in spots:
		if placed.size() >= PUMPS:
			break
		var far_enough := true
		for p in placed:
			if absi(p.x - spot.x) + absi(p.y - spot.y) < PUMP_SPACING:
				far_enough = false
		if far_enough and _connect_pump(session, a, spot):
			placed.append(spot)
	if placed.is_empty():
		failures.append("Couldn't connect any water pump")

static func pump_spots(g: Grid, a: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var fp := Defs.footprint(Defs.BType.WATER_PUMP)
	var keep_clear := a.grow_individual(SIDE_MARGIN, 1, SIDE_MARGIN, 1)
	for y in range(0, g.height - fp.y):
		for x in range(0, g.width - fp.x):
			var r := Rect2i(Vector2i(x, y), fp)
			if not r.intersects(keep_clear) and _dry(g, r) and g.rect_touches_water(r):
				out.append(Vector2i(x, y))
	var centre := Vector2(a.get_center())
	out.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		return Vector2(p).distance_squared_to(centre) < Vector2(q).distance_squared_to(centre))
	return out

static func _dry(g: Grid, r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_terrain(x, y) == Defs.Terrain.WATER:
				return false
	return true

## Tries the road ends around the pump until a route validates; applies it only if the
## pump itself will still fit afterwards.
static func _connect_pump(session: Node, a: Rect2i, spot: Vector2i) -> bool:
	var state: CityState = session.state
	var fp := Defs.footprint(Defs.BType.WATER_PUMP)
	var pump := Rect2i(spot, fp)
	var hub := Vector2i(clampi(spot.x, a.position.x, a.end.x - 1), clampi(spot.y, a.position.y, a.end.y - 1))
	var ends: Array[Vector2i] = []
	for x in range(spot.x, spot.x + fp.x):
		ends.append_array([Vector2i(x, spot.y - 1), Vector2i(x, spot.y + fp.y)])
	for y in range(spot.y, spot.y + fp.y):
		ends.append_array([Vector2i(spot.x - 1, y), Vector2i(spot.x + fp.x, y)])
	var place := {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.WATER_PUMP, "x": spot.x, "y": spot.y}
	for e in ends:
		for vertical in [false, true]:
			var road := {"type": Commands.ROAD_LINE, "ax": hub.x, "ay": hub.y, "bx": e.x, "by": e.y, "vertical_first": vertical}
			if Commands.validate(state, road) != "" or _path_hits(road, pump):
				continue
			session.submit(road)
			return session.submit(place) == ""
	return false

static func _path_hits(road: Dictionary, r: Rect2i) -> bool:
	for p in CommandUtil.road_path(road):
		if r.has_point(p):
			return true
	return false

static func zone_for_col(col: int) -> int:
	if col <= 1:
		return Defs.Zone.R
	return Defs.Zone.C if col == 2 else Defs.Zone.I

static func _zones(session: Node, a: Rect2i, failures: Array[String]) -> void:
	for row in ROWS:
		for col in COLS:
			if Vector2i(col, row) == CIVIC_BLOCK:
				continue
			_submit(session, {"type": Commands.ZONE_RECT, "zone": zone_for_col(col),
				"x": a.position.x + col * BLOCK_W + 1, "y": a.position.y + row * BLOCK_H + 1,
				"w": BLOCK_W - 1, "h": BLOCK_H - 1}, failures)

## Services fill the civic block; they need the population the first half of the run built.
static func _services(session: Node, a: Rect2i, failures: Array[String]) -> void:
	var bx: int = a.position.x + CIVIC_BLOCK.x * BLOCK_W
	var by: int = a.position.y + CIVIC_BLOCK.y * BLOCK_H
	var north: Array = [[Defs.BType.POLICE, 1], [Defs.BType.CLINIC, 3], [Defs.BType.FIRE, 5], [Defs.BType.SCHOOL, 8]]
	for s: Array in north:
		_submit(session, {"type": Commands.PLACE_BUILDING, "btype": s[0], "x": bx + s[1], "y": by + 1}, failures)
	for i in 5:
		_submit(session, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.PARK, "x": bx + 1 + i * 2, "y": by + 6}, failures)
