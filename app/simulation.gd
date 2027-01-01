class_name Simulation
extends RefCounted
## Host-side daily tick: date, abandonment, growth, level-ups. Returns a delta that
## clients apply with Simulation.apply_delta() to mirror the host exactly.
##
## Delta: { day, money, rng_state, stats, history, unlocked,
##          added: [building dict], updated: [building dict], removed: [id],
##          cleared_trees: [tile index], dirty: [x, y, w, h] (or []),
##          milestones: [names reached this tick] }

static func tick(state: CityState) -> Dictionary:
	var rng := Rng.new()
	rng.set_state(state.rng_state)
	var ctx := {"added": {}, "updated": {}, "removed": [], "cleared_trees": [], "dirty": Rect2i()}
	state.day += 1
	for id in Happiness.update(state):
		ctx["updated"][id] = true
	_distress_pass(state, ctx)
	_spawn_pass(state, rng, ctx)
	_level_pass(state, rng, ctx)
	if not (ctx["added"].is_empty() and ctx["updated"].is_empty() and ctx["removed"].is_empty()):
		Utilities.recompute(state)
	Demand.update(state)
	var reached := Milestones.update(state)
	if Economy.is_month_end(state):
		Economy.monthly(state)
	state.rng_state = rng.get_state()
	var delta := _make_delta(state, ctx)
	delta["milestones"] = reached
	return delta

static func capacity_for(btype: int, level: int) -> int:
	var caps: Array = Defs.GROWN_CAPACITY[btype]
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

# --- Passes --------------------------------------------------------------------
static func _distress_pass(state: CityState, ctx: Dictionary) -> void:
	var g := state.grid
	for id in _ids_sorted(state):
		var b: Dictionary = state.buildings[id]
		if not Defs.is_grown(int(b["type"])):
			continue
		if int(b["abandoned"]) == 1:
			b["abandoned_days"] = int(b["abandoned_days"]) + 1
			if int(b["abandoned_days"]) >= Defs.ABANDONED_DAYS_TO_COLLAPSE:
				_touch(ctx, state.remove_building(id))
				ctx["removed"].append(id)
				ctx["updated"].erase(id)
			else:
				ctx["updated"][id] = true  # abandoned_days must reach clients
			continue
		var distressed: bool = not g.is_powered(int(b["x"]), int(b["y"])) \
				or int(b["happiness"]) < Defs.DISTRESS_HAPPINESS
		var before: int = int(b["distress_days"])
		b["distress_days"] = before + 1 if distressed else 0
		if int(b["distress_days"]) >= Defs.DISTRESS_DAYS_TO_ABANDON:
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

static func _spawn_pass(state: CityState, rng: Rng, ctx: Dictionary) -> void:
	var cands := _spawn_candidates(state)
	if cands.is_empty():
		return
	var g := state.grid
	var pop: int = int(state.stats.get("population", 0))
	var cap: int = mini(Defs.SPAWN_CAP_BASE + pop / Defs.SPAWN_CAP_PER_POP, Defs.SPAWN_CAP_MAX)
	var spare: int = int(state.stats.get("power_capacity", 0)) - int(state.stats.get("power_used", 0))
	var spawned := 0
	for attempt in cap * Defs.SPAWN_ATTEMPTS_PER_CAP:
		if spawned >= cap:
			break
		var i: int = cands[rng.range_i(0, cands.size() - 1)]
		if g.building[i] != 0:
			continue
		var zone: int = g.zone[i]
		var demand := _demand_for_zone(state, zone)
		if demand <= 0.0 or not rng.chance(Defs.SPAWN_CHANCE_MIN + demand * Defs.SPAWN_CHANCE_SCALE):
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

static func _level_pass(state: CityState, rng: Rng, ctx: Dictionary) -> void:
	var g := state.grid
	var cands: Array = []
	for id in _ids_sorted(state):
		var b: Dictionary = state.buildings[id]
		if not Defs.is_grown(int(b["type"])) or int(b["abandoned"]) == 1 or int(b["level"]) >= Defs.MAX_LEVEL:
			continue
		var x: int = int(b["x"])
		var y: int = int(b["y"])
		if g.is_powered(x, y) and g.is_watered(x, y) and int(b["happiness"]) >= Defs.LEVEL_MIN_HAPPINESS:
			cands.append(id)
	if cands.is_empty():
		return
	var pop: int = int(state.stats.get("population", 0))
	var cap: int = mini(Defs.LEVEL_CAP_BASE + pop / Defs.LEVEL_CAP_PER_POP, Defs.LEVEL_CAP_MAX)
	var done := 0
	for attempt in cap * Defs.SPAWN_ATTEMPTS_PER_CAP:
		if done >= cap:
			break
		var id: int = cands[rng.range_i(0, cands.size() - 1)]
		var b: Dictionary = state.buildings[id]
		if int(b["level"]) >= Defs.MAX_LEVEL:
			continue
		var demand := _demand_for_zone(state, int(b["zone"]))
		if demand <= 0.0 or not rng.chance(demand * Defs.LEVEL_CHANCE_SCALE):
			continue
		b["level"] = int(b["level"]) + 1
		_set_capacity(b)
		if not ctx["added"].has(id):
			ctx["updated"][id] = true
		_touch(ctx, state.building_rect(id))
		done += 1

# --- Delta ---------------------------------------------------------------------
## Mirror a host tick on a client. Removals run first: a tile freed by a collapse can
## be regrown in the same tick. Stats are set last so they match the host exactly.
static func apply_delta(state: CityState, delta: Dictionary) -> void:
	var g := state.grid
	for id in delta["removed"]:
		state.remove_building(int(id))
	for raw in delta["added"]:
		var b: Dictionary = (raw as Dictionary).duplicate(true)
		var id: int = int(b["id"])
		state.buildings[id] = b
		for y in range(int(b["y"]), int(b["y"]) + int(b["h"])):
			for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
				g.set_building(x, y, id)
	for raw in delta["updated"]:
		var b: Dictionary = (raw as Dictionary).duplicate(true)
		state.buildings[int(b["id"])] = b
	for i in delta["cleared_trees"]:
		g.terrain[int(i)] = Defs.Terrain.GRASS
	state.day = int(delta["day"])
	state.money = int(delta["money"])
	state.next_id = int(delta["next_id"])
	state.rng_state = str(delta["rng_state"]).to_int()
	state.unlocked.assign(delta["unlocked"])
	state.history = (delta["history"] as Dictionary).duplicate(true)
	Utilities.recompute(state)
	state.stats = (delta["stats"] as Dictionary).duplicate(true)

static func _make_delta(state: CityState, ctx: Dictionary) -> Dictionary:
	var added: Array = []
	for id in ctx["added"]:
		added.append(state.buildings[id].duplicate())
	var updated: Array = []
	for id in ctx["updated"]:
		if state.buildings.has(id) and not ctx["added"].has(id):
			updated.append(state.buildings[id].duplicate())
	var d: Rect2i = ctx["dirty"]
	return {
		"day": state.day,
		"money": state.money,
		"rng_state": str(state.rng_state),
		"stats": state.stats.duplicate(true),
		"history": state.history.duplicate(true),
		"unlocked": state.unlocked.duplicate(),
		"next_id": state.next_id,
		"added": added,
		"updated": updated,
		"removed": ctx["removed"].duplicate(),
		"cleared_trees": ctx["cleared_trees"].duplicate(),
		"dirty": [] if d.size == Vector2i.ZERO else [d.position.x, d.position.y, d.size.x, d.size.y],
	}
