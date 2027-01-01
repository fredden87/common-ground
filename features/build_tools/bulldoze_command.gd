# layer: sim
class_name BulldozeCommand
extends RefCounted
## bulldoze_rect {x, y, w, h}. Used via Commands.

static func cost(state: CityState, cmd: Dictionary) -> int:
	return _rect_cost(state, CommandUtil.cmd_rect(cmd))

static func validate(state: CityState, cmd: Dictionary) -> String:
	var r := state.grid.clip(CommandUtil.cmd_rect(cmd))
	if r.size.x <= 0 or r.size.y <= 0:
		return "Out of bounds"
	if not _has_anything(state, r):
		return "Nothing to bulldoze"
	return CommandUtil.check_funds(state, _rect_cost(state, r))

static func _has_anything(state: CityState, r: Rect2i) -> bool:
	var g := state.grid
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_net(x, y) != Defs.Net.NONE or g.get_building(x, y) != 0 \
					or g.get_zone(x, y) != Defs.Zone.NONE or g.get_terrain(x, y) == Defs.Terrain.TREES:
				return true
	return false

## $2 per tile that holds a road/line/tree, plus $2 per tile of each building touched.
static func _rect_cost(state: CityState, r: Rect2i) -> int:
	var g := state.grid
	r = g.clip(r)
	var tiles := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_building(x, y) == 0 and (g.get_net(x, y) != Defs.Net.NONE \
					or g.get_terrain(x, y) == Defs.Terrain.TREES):
				tiles += 1
	for id in CommandUtil.buildings_in(state, r):
		var br := state.building_rect(id)
		tiles += br.size.x * br.size.y
	return tiles * Defs.COST_BULLDOZE

static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var g := state.grid
	var r := g.clip(CommandUtil.cmd_rect(cmd))
	state.money -= _rect_cost(state, r)
	var changed := r
	for id in CommandUtil.buildings_in(state, r):
		changed = changed.merge(state.remove_building(id))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.set_net(x, y, Defs.Net.NONE)
			g.set_zone(x, y, Defs.Zone.NONE)
			if g.get_terrain(x, y) == Defs.Terrain.TREES:
				g.set_terrain(x, y, Defs.Terrain.GRASS)
	return g.clip(changed.grow(1))
