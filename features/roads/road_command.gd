# layer: sim
class_name RoadCommand
extends RefCounted
## road_line {ax, ay, bx, by, vertical_first}. Used via Commands.

static func cost(state: CityState, cmd: Dictionary) -> int:
	return _path_cost(state, CommandUtil.road_path(cmd))

static func validate(state: CityState, cmd: Dictionary) -> String:
	var path := CommandUtil.road_path(cmd)
	var g := state.grid
	for p in path:
		if not g.in_bounds_v(p):
			return "Out of bounds"
		if g.get_terrain(p.x, p.y) == Defs.Terrain.WATER:
			return "Can't build roads on water"
		if g.get_building(p.x, p.y) != 0:
			return "Blocked by a building"
	if _path_cost(state, path) == 0:
		return "Road already there"
	return CommandUtil.check_funds(state, _path_cost(state, path))

static func _path_cost(state: CityState, path: Array[Vector2i]) -> int:
	var g := state.grid
	var c := 0
	for p in path:
		if not g.in_bounds_v(p) or g.get_net(p.x, p.y) == Defs.Net.ROAD:
			continue
		c += Defs.COST_ROAD
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			c += Defs.COST_TREE_CLEAR
	return c

static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var path := CommandUtil.road_path(cmd)
	state.money -= _path_cost(state, path)
	var g := state.grid
	for p in path:
		g.set_net(p.x, p.y, Defs.Net.ROAD)
		g.set_zone(p.x, p.y, Defs.Zone.NONE)
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			g.set_terrain(p.x, p.y, Defs.Terrain.GRASS)
	# Neighbours' road masks change too, so grow the dirty rect by one.
	return g.clip(CommandUtil.path_bounds(path).grow(1))
