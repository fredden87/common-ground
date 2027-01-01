# layer: sim
class_name CmdZone
extends RefCounted
## zone_rect {x,y,w,h,zone} and dezone_rect {x,y,w,h}. Used via Commands.

## Tiles in r that zone_rect would (re)zone to `zone`.
static func zone_tiles(state: CityState, r: Rect2i, zone: int) -> Array[Vector2i]:
	var g := state.grid
	r = g.clip(r)
	var out: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_zone(x, y) == zone or g.get_building(x, y) != 0:
				continue
			if g.get_net(x, y) != Defs.Net.NONE or g.get_terrain(x, y) == Defs.Terrain.WATER:
				continue
			if not g.road_within(x, y, Defs.ZONE_ROAD_DISTANCE):
				continue
			out.append(Vector2i(x, y))
	return out

static func zone_cost(state: CityState, cmd: Dictionary) -> int:
	return zone_tiles(state, CommandUtil.cmd_rect(cmd), int(cmd.get("zone", 0))).size() * Defs.COST_ZONE

static func validate_zone(state: CityState, cmd: Dictionary) -> String:
	var z: int = int(cmd.get("zone", 0))
	if z != Defs.Zone.R and z != Defs.Zone.C and z != Defs.Zone.I:
		return "Invalid zone type"
	var r := state.grid.clip(CommandUtil.cmd_rect(cmd))
	if r.size.x <= 0 or r.size.y <= 0:
		return "Out of bounds"
	var n := zone_tiles(state, r, z).size()
	if n == 0:
		return "Nothing to zone (must be within %d tiles of a road)" % Defs.ZONE_ROAD_DISTANCE
	return CommandUtil.check_funds(state, n * Defs.COST_ZONE)

static func apply_zone(state: CityState, cmd: Dictionary) -> Rect2i:
	var z: int = int(cmd.get("zone", 0))
	var r := state.grid.clip(CommandUtil.cmd_rect(cmd))
	var tiles := zone_tiles(state, r, z)
	state.money -= tiles.size() * Defs.COST_ZONE
	for p in tiles:
		state.grid.set_zone(p.x, p.y, z)
	return r

## Grown (R/C/I) building ids touched by r.
static func _grown_in(state: CityState, r: Rect2i) -> Array[int]:
	var ids: Array[int] = []
	for id in CommandUtil.buildings_in(state, r):
		if Defs.is_grown(int(state.buildings[id]["type"])):
			ids.append(id)
	return ids

static func validate_dezone(state: CityState, cmd: Dictionary) -> String:
	var g := state.grid
	var r := g.clip(CommandUtil.cmd_rect(cmd))
	if r.size.x <= 0 or r.size.y <= 0:
		return "Out of bounds"
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_zone(x, y) != Defs.Zone.NONE:
				return ""
	return "Nothing to dezone"

static func apply_dezone(state: CityState, cmd: Dictionary) -> Rect2i:
	var g := state.grid
	var r := g.clip(CommandUtil.cmd_rect(cmd))
	var changed := r
	for id in _grown_in(state, r):
		var br := state.remove_building(id)
		changed = changed.merge(br)
		for y in range(br.position.y, br.end.y):
			for x in range(br.position.x, br.end.x):
				g.set_zone(x, y, Defs.Zone.NONE)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_building(x, y) == 0:
				g.set_zone(x, y, Defs.Zone.NONE)
	return changed
