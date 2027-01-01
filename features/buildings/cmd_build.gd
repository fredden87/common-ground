# layer: sim
class_name CmdBuild
extends RefCounted
## place_building {btype, x, y}: power plant, water pump, services, park. Used via Commands.

static func footprint_rect(cmd: Dictionary) -> Rect2i:
	var fp := Defs.footprint(int(cmd.get("btype", 0)))
	return Rect2i(int(cmd.get("x", 0)), int(cmd.get("y", 0)), fp.x, fp.y)

static func is_placeable(btype: int) -> bool:
	return Defs.BUILDING_COST.has(btype)

static func build_cost(state: CityState, cmd: Dictionary) -> int:
	var btype: int = int(cmd.get("btype", 0))
	if not is_placeable(btype):
		return 0
	var c: int = Defs.BUILDING_COST[btype]
	var r := state.grid.clip(footprint_rect(cmd))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if state.grid.get_terrain(x, y) == Defs.Terrain.TREES:
				c += Defs.COST_TREE_CLEAR
	return c

static func validate(state: CityState, cmd: Dictionary) -> String:
	var btype: int = int(cmd.get("btype", 0))
	if not is_placeable(btype):
		return "Can't place that"
	if not Milestones.is_unlocked(state, btype):
		return "Locked: reach %d population" % Milestones.required_pop(btype)
	var g := state.grid
	var r := footprint_rect(cmd)
	if g.clip(r) != r:
		return "Out of bounds"
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_terrain(x, y) == Defs.Terrain.WATER:
				return "Can't build on water"
			if g.get_building(x, y) != 0:
				return "Overlaps a building"
			if g.get_net(x, y) != Defs.Net.NONE:
				return "Overlaps a road or power line"
	if not g.rect_touches_road(r):
		return "Must be next to a road"
	if btype == Defs.BType.WATER_PUMP and not g.rect_touches_water(r):
		return "Water pump must be next to water"
	return CommandUtil.check_funds(state, build_cost(state, cmd))

static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var btype: int = int(cmd.get("btype", 0))
	var r := footprint_rect(cmd)
	state.money -= build_cost(state, cmd)
	var g := state.grid
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.set_zone(x, y, Defs.Zone.NONE)
			if g.get_terrain(x, y) == Defs.Terrain.TREES:
				g.set_terrain(x, y, Defs.Terrain.GRASS)
	state.add_building(btype, r, {"owner": int(cmd.get("player_id", 0))})
	return r
