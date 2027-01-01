# layer: sim
class_name Utilities
extends RefCounted
## Derives grid.power / grid.water and utility stats from the network layout.
## Power: flood fill from power plants through roads, power lines and buildings.
## Water: flood fill from *powered* pumps through roads (pipes); buildings touching a
## watered road draw from it. Each network's capacity is allocated to buildings in
## ascending id order (oldest first) so shortages are deterministic.

const WATER_PUMP_CAPACITY: int = 500
const WATER_USE_GROWN: Dictionary = { Defs.BType.RES: 4, Defs.BType.COM: 4, Defs.BType.IND: 6 }
const POWER_USE_PLACED: Dictionary = {
	Defs.BType.WATER_PUMP: 20, Defs.BType.POLICE: 10, Defs.BType.FIRE: 10, Defs.BType.CLINIC: 12, Defs.BType.SCHOOL: 12,
}
const WATER_USE_PLACED: Dictionary = { Defs.BType.POLICE: 5, Defs.BType.FIRE: 10, Defs.BType.CLINIC: 8, Defs.BType.SCHOOL: 8 }

static func power_use(b: Dictionary) -> int:
	var t: int = int(b["type"])
	if Defs.POWER_USE_GROWN.has(t):
		return Defs.POWER_USE_GROWN[t] * int(b["level"])
	return POWER_USE_PLACED.get(t, 0)

static func water_use(b: Dictionary) -> int:
	var t: int = int(b["type"])
	if WATER_USE_GROWN.has(t):
		return WATER_USE_GROWN[t] * int(b["level"])
	return WATER_USE_PLACED.get(t, 0)

static func recompute(state: CityState) -> void:
	var g := state.grid
	g.power.fill(0)
	g.water.fill(0)
	_compute_power(state)
	_compute_water(state)

static func _ids_sorted(state: CityState) -> Array:
	var ids: Array = state.buildings.keys()
	ids.sort()
	return ids

## BFS from `seeds` over conductor tiles (roads_only: road tiles; else any road/line/
## building tile), writing `comp_id` into `labels`. Returns the visited tile indices.
static func _flood(g: Grid, seeds: PackedInt32Array, labels: PackedInt32Array, comp_id: int,
		roads_only: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	for sidx in seeds:
		if labels[sidx] == 0:
			labels[sidx] = comp_id
			out.append(sidx)
	var w: int = g.width
	var n: int = g.size()
	var net := g.net
	var bld := g.building
	var head := 0
	while head < out.size():
		var i: int = out[head]
		head += 1
		var x: int = i % w
		for j in [i + 1, i - 1, i + w, i - w]:
			if j < 0 or j >= n:
				continue
			if (j == i + 1 and x == w - 1) or (j == i - 1 and x == 0):
				continue
			if labels[j] != 0:
				continue
			var ok: bool = net[j] == Defs.Net.ROAD if roads_only else (net[j] != Defs.Net.NONE or bld[j] != 0)
			if ok:
				labels[j] = comp_id
				out.append(j)
	return out

static func _rect_indices(g: Grid, r: Rect2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			out.append(g.idx(x, y))
	return out

static func _mark_building(state: CityState, id: int, layer: PackedByteArray) -> void:
	for i in _rect_indices(state.grid, state.building_rect(id)):
		layer[i] = 1

static func _compute_power(state: CityState) -> void:
	var g := state.grid
	var labels := PackedInt32Array(); labels.resize(g.size())
	var capacity: Dictionary = {}  # comp -> int
	var next_comp := 1
	var total_cap := 0
	var ids := _ids_sorted(state)
	for id in ids:
		if int(state.buildings[id]["type"]) != Defs.BType.POWER_PLANT:
			continue
		var r := state.building_rect(id)
		var comp: int = labels[g.idx(r.position.x, r.position.y)]
		if comp == 0:
			comp = next_comp
			next_comp += 1
			var tiles := _flood(g, _rect_indices(g, r), labels, comp, false)
			for i in tiles:
				if g.building[i] == 0:
					g.power[i] = 1  # network tiles (roads/lines) show as live
		capacity[comp] = int(capacity.get(comp, 0)) + Defs.POWER_PLANT_CAPACITY
		total_cap += Defs.POWER_PLANT_CAPACITY
	var used := 0
	for id in ids:
		var b: Dictionary = state.buildings[id]
		var comp: int = labels[g.idx(int(b["x"]), int(b["y"]))]
		if comp == 0:
			continue
		var need := power_use(b)
		if need <= int(capacity[comp]):
			capacity[comp] = int(capacity[comp]) - need
			used += need
			_mark_building(state, id, g.power)
	state.stats["power_capacity"] = total_cap
	state.stats["power_used"] = used

## Indices of road tiles orthogonally adjacent to rect r, in a fixed edge order.
static func _adjacent_roads(g: Grid, r: Rect2i) -> PackedInt32Array:
	var out := PackedInt32Array()
	for x in range(r.position.x, r.end.x):
		for y in [r.position.y - 1, r.end.y]:
			if g.is_road(x, y):
				out.append(g.idx(x, y))
	for y in range(r.position.y, r.end.y):
		for x in [r.position.x - 1, r.end.x]:
			if g.is_road(x, y):
				out.append(g.idx(x, y))
	return out

static func _compute_water(state: CityState) -> void:
	var g := state.grid
	var labels := PackedInt32Array(); labels.resize(g.size())
	var capacity: Dictionary = {}
	var next_comp := 1
	var total_cap := 0
	var ids := _ids_sorted(state)
	for id in ids:
		var b: Dictionary = state.buildings[id]
		if int(b["type"]) != Defs.BType.WATER_PUMP or g.power[g.idx(int(b["x"]), int(b["y"]))] == 0:
			continue
		var r := state.building_rect(id)
		_mark_building(state, id, g.water)
		var roads := _adjacent_roads(g, r)
		var comp := 0
		for i in roads:  # join an existing network if this pump touches one
			if labels[i] != 0:
				comp = labels[i]
				break
		if comp == 0:
			comp = next_comp
			next_comp += 1
		var tiles := _flood(g, roads, labels, comp, true)
		# A pump bridging two previously separate networks: merge their capacity.
		for i in roads:
			var other: int = labels[i]
			if other != comp and capacity.has(other):
				capacity[comp] = int(capacity.get(comp, 0)) + int(capacity[other])
				capacity.erase(other)
				for k in labels.size():
					if labels[k] == other:
						labels[k] = comp
		for i in tiles:
			g.water[i] = 1
		capacity[comp] = int(capacity.get(comp, 0)) + WATER_PUMP_CAPACITY
		total_cap += WATER_PUMP_CAPACITY
	var used := 0
	for id in ids:
		var b: Dictionary = state.buildings[id]
		var need := water_use(b)
		if need == 0 or int(b["type"]) == Defs.BType.WATER_PUMP:
			continue
		var comp := 0
		for i in _adjacent_roads(g, state.building_rect(id)):
			if labels[i] != 0 and capacity.has(labels[i]):
				comp = labels[i]
				break
		if comp != 0 and need <= int(capacity[comp]):
			capacity[comp] = int(capacity[comp]) - need
			used += need
			_mark_building(state, id, g.water)
	state.stats["water_capacity"] = total_cap
	state.stats["water_used"] = used
