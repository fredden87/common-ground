# layer: sim
class_name CmdNet
extends RefCounted
## power_line {ax, ay, bx, by, vertical_first}. Roads already conduct, so road tiles are
## skipped (free). Used via Commands.

static func _cost_path(state: CityState, path: Array[Vector2i]) -> int:
	var g := state.grid
	var c := 0
	for p in path:
		if not g.in_bounds_v(p) or g.get_net(p.x, p.y) != Defs.Net.NONE:
			continue
		c += Defs.COST_POWER_LINE
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			c += Defs.COST_TREE_CLEAR
	return c

static func line_cost(state: CityState, cmd: Dictionary) -> int:
	return _cost_path(state, CommandUtil.road_path(cmd))

static func validate(state: CityState, cmd: Dictionary) -> String:
	var path := CommandUtil.road_path(cmd)
	var g := state.grid
	for p in path:
		if not g.in_bounds_v(p):
			return "Out of bounds"
		if g.get_terrain(p.x, p.y) == Defs.Terrain.WATER:
			return "Can't build power lines on water"
		if g.get_building(p.x, p.y) != 0:
			return "Blocked by a building"
	var c := _cost_path(state, path)
	if c == 0:
		return "Already connected"
	return CommandUtil.check_funds(state, c)

static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var path := CommandUtil.road_path(cmd)
	state.money -= _cost_path(state, path)
	var g := state.grid
	for p in path:
		if g.get_net(p.x, p.y) != Defs.Net.NONE:
			continue
		g.set_net(p.x, p.y, Defs.Net.POWER_LINE)
		g.set_zone(p.x, p.y, Defs.Zone.NONE)
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			g.set_terrain(p.x, p.y, Defs.Terrain.GRASS)
	return g.clip(CommandUtil.path_bounds(path).grow(1))
