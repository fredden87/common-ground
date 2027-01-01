# layer: sim
class_name Simulation
extends RefCounted
## Host-side daily tick. Returns a delta that clients apply with Simulation.apply_delta() to
## mirror the host exactly. The order of the calls in tick() is part of the rules: it decides
## the order of the RNG draws, which must be the same on every peer.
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
	Growth.distress_pass(state, ctx)
	Growth.spawn_pass(state, rng, ctx)
	Growth.level_pass(state, rng, ctx)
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
