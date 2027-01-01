# layer: sim
class_name Growth
extends RefCounted
## How zoned land develops: distress and collapse, new buildings, level-ups. Each pass records what
## it changed in ctx (see Simulation.tick), from which the tick's delta is made.

## Residents (RES) or jobs (COM/IND) per level; index = level.
const GROWN_CAPACITY: Dictionary = {
	Defs.BType.RES: [0, 6, 18, 45],
	Defs.BType.COM: [0, 4, 12, 30],
	Defs.BType.IND: [0, 8, 20, 40],
}
const SPAWN_CAP_BASE: int = 4          ## max new buildings per tick…
const SPAWN_CAP_PER_POP: int = 400     ## …+1 per this many residents
const SPAWN_CAP_MAX: int = 12
const LEVEL_CAP_BASE: int = 2
const LEVEL_CAP_PER_POP: int = 1000
const LEVEL_CAP_MAX: int = 6
const SPAWN_ATTEMPTS_PER_CAP: int = 3  ## random candidate picks per allowed spawn
const SPAWN_CHANCE_MIN: float = 0.15   ## chance = MIN + demand × SCALE
const SPAWN_CHANCE_SCALE: float = 0.7
const LEVEL_CHANCE_SCALE: float = 0.25
const LEVEL_MIN_HAPPINESS: int = 50
const DISTRESS_HAPPINESS: int = 15     ## below this counts as distress
const DISTRESS_DAYS_TO_ABANDON: int = 30
const ABANDONED_DAYS_TO_COLLAPSE: int = 90

static func capacity_for(btype: int, level: int) -> int:
	var caps: Array = GROWN_CAPACITY[btype]
	return int(caps[clampi(level, 0, Defs.MAX_LEVEL)])

static func _set_capacity(b: Dictionary) -> void:
	var t: int = int(b["type"])
	var cap := capacity_for(t, int(b["level"])) if int(b["abandoned"]) == 0 else 0
	b["pop"] = cap if t == Defs.BType.RES else 0
	b["jobs"] = cap if t != Defs.BType.RES else 0

static func _demand_for_zone(state: CityState, zone: int) -> float:
	match zone:
		Defs.Zone.R: return float(state.stats.get("demand_r", 0.0))
		Defs.Zone.C: return float(state.stats.get("demand_c", 0.0))
		Defs.Zone.I: return float(state.stats.get("demand_i", 0.0))
	return 0.0

static func _touch(ctx: Dictionary, r: Rect2i) -> void:
	var d: Rect2i = ctx["dirty"]
	ctx["dirty"] = r if d.size == Vector2i.ZERO else d.merge(r)

static func _ids_sorted(state: CityState) -> Array:
	var ids: Array = state.buildings.keys()
	ids.sort()
	return ids

# --- Passes: called by Simulation.tick in this order -------------------------------
static func distress_pass(state: CityState, ctx: Dictionary) -> void:
	var g := state.grid
	for id in _ids_sorted(state):
		var b: Dictionary = state.buildings[id]
		if not Defs.is_grown(int(b["type"])):
			continue
		if int(b["abandoned"]) == 1:
			b["abandoned_days"] = int(b["abandoned_days"]) + 1
			if int(b["abandoned_days"]) >= ABANDONED_DAYS_TO_COLLAPSE:
				_touch(ctx, state.remove_building(id))
				ctx["removed"].append(id)
				ctx["updated"].erase(id)
			else:
				ctx["updated"][id] = true  # abandoned_days must reach clients
			continue
		var distressed: bool = not g.is_powered(int(b["x"]), int(b["y"])) \
				or int(b["happiness"]) < DISTRESS_HAPPINESS
		var before: int = int(b["distress_days"])
		b["distress_days"] = before + 1 if distressed else 0
		if int(b["distress_days"]) >= DISTRESS_DAYS_TO_ABANDON:
			b["abandoned"] = 1
			b["abandoned_days"] = 0
			_set_capacity(b)
			_touch(ctx, state.building_rect(id))
		if int(b["distress_days"]) != before or int(b["abandoned"]) == 1:
			ctx["updated"][id] = true

## Zoned, empty, near a road, next to a powered tile.
static func _spawn_candidates(state: CityState) -> PackedInt32Array:
	var g := state.grid
	var out := PackedInt32Array()
	for i in g.size():
		if g.zone[i] == Defs.Zone.NONE or g.building[i] != 0:
			continue
		var x: int = i % g.width
		var y: int = i / g.width
		var lit := false
		for d in Grid.DIRS4:
			if g.in_bounds(x + d.x, y + d.y) and g.power[g.idx(x + d.x, y + d.y)] != 0:
				lit = true
				break
		if lit and g.road_within(x, y, Defs.ZONE_ROAD_DISTANCE):
			out.append(i)
	return out

static func spawn_pass(state: CityState, rng: Rng, ctx: Dictionary) -> void:
	var cands := _spawn_candidates(state)
	if cands.is_empty():
		return
	var g := state.grid
	var pop: int = int(state.stats.get("population", 0))
	var cap: int = mini(SPAWN_CAP_BASE + pop / SPAWN_CAP_PER_POP, SPAWN_CAP_MAX)
	var spare: int = int(state.stats.get("power_capacity", 0)) - int(state.stats.get("power_used", 0))
	var spawned := 0
	for attempt in cap * SPAWN_ATTEMPTS_PER_CAP:
		if spawned >= cap:
			break
		var i: int = cands[rng.range_i(0, cands.size() - 1)]
		if g.building[i] != 0:
			continue
		var zone: int = g.zone[i]
		var demand := _demand_for_zone(state, zone)
		if demand <= 0.0 or not rng.chance(SPAWN_CHANCE_MIN + demand * SPAWN_CHANCE_SCALE):
			continue
		var btype: int = Defs.BTYPE_FOR_ZONE[zone]
		var need: int = Defs.POWER_USE_GROWN[btype]
		if need > spare:
			continue
		spare -= need
		var p := g.pos(i)
		if g.terrain[i] == Defs.Terrain.TREES:
			g.terrain[i] = Defs.Terrain.GRASS
			ctx["cleared_trees"].append(i)
		var id := state.add_building(btype, Rect2i(p, Vector2i.ONE), {"seed": rng.range_i(0, 1 << 30)})
		_set_capacity(state.buildings[id])
		ctx["added"][id] = true
		_touch(ctx, Rect2i(p, Vector2i.ONE))
		spawned += 1

static func level_pass(state: CityState, rng: Rng, ctx: Dictionary) -> void:
	var g := state.grid
	var cands: Array = []
	for id in _ids_sorted(state):
		var b: Dictionary = state.buildings[id]
		if not Defs.is_grown(int(b["type"])) or int(b["abandoned"]) == 1 or int(b["level"]) >= Defs.MAX_LEVEL:
			continue
		var x: int = int(b["x"])
		var y: int = int(b["y"])
		if g.is_powered(x, y) and g.is_watered(x, y) and int(b["happiness"]) >= LEVEL_MIN_HAPPINESS:
			cands.append(id)
	if cands.is_empty():
		return
	var pop: int = int(state.stats.get("population", 0))
	var cap: int = mini(LEVEL_CAP_BASE + pop / LEVEL_CAP_PER_POP, LEVEL_CAP_MAX)
	var done := 0
	for attempt in cap * SPAWN_ATTEMPTS_PER_CAP:
		if done >= cap:
			break
		var id: int = cands[rng.range_i(0, cands.size() - 1)]
		var b: Dictionary = state.buildings[id]
		if int(b["level"]) >= Defs.MAX_LEVEL:
			continue
		var demand := _demand_for_zone(state, int(b["zone"]))
		if demand <= 0.0 or not rng.chance(demand * LEVEL_CHANCE_SCALE):
			continue
		b["level"] = int(b["level"]) + 1
		_set_capacity(b)
		if not ctx["added"].has(id):
			ctx["updated"][id] = true
		_touch(ctx, state.building_rect(id))
		done += 1
