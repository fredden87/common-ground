class_name Commands
extends RefCounted
## Player actions. A command is a JSON/RPC-safe Dictionary {type, player_id, ...ints}.
## validate() returns "" when ok, else a human-readable reason.
## apply() assumes validate() passed; mutates state; returns the changed tile rect.

const ROAD_LINE := "road_line"          ## ax, ay, bx, by, [vertical_first]
const BULLDOZE_RECT := "bulldoze_rect"  ## x, y, w, h
const ZONE_RECT := "zone_rect"          ## x, y, w, h, zone (Defs.Zone R/C/I)
const DEZONE_RECT := "dezone_rect"      ## x, y, w, h
const PLACE_BUILDING := "place_building"  ## btype (Defs.BType), x, y (top-left)
const POWER_LINE := "power_line"        ## ax, ay, bx, by, [vertical_first]
const SET_TAX := "set_tax"              ## rate (0..MAX_TAX_RATE) — host-only (net layer)
const SET_SPEED := "set_speed"          ## speed (one of Defs.SPEEDS) — host-only (net layer)

static func validate(state: CityState, cmd: Dictionary) -> String:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return _validate_road_line(state, cmd)
		BULLDOZE_RECT:
			return _validate_bulldoze(state, cmd)
		ZONE_RECT:
			return CmdZone.validate_zone(state, cmd)
		DEZONE_RECT:
			return CmdZone.validate_dezone(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.validate(state, cmd)
		POWER_LINE:
			return CmdNet.validate(state, cmd)
		SET_TAX:
			var r: int = int(cmd.get("rate", -1))
			return "" if r >= 0 and r <= Defs.MAX_TAX_RATE else "Invalid tax rate"
		SET_SPEED:
			return "" if Defs.SPEEDS.has(int(cmd.get("speed", -1))) else "Invalid speed"
	return "Unknown command"

## Utility networks are recomputed after every command so power/water flags are always
## consistent on every peer.
static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var changed := _apply_inner(state, cmd)
	Utilities.recompute(state)
	return changed

static func _apply_inner(state: CityState, cmd: Dictionary) -> Rect2i:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return _apply_road_line(state, cmd)
		BULLDOZE_RECT:
			return _apply_bulldoze(state, cmd)
		ZONE_RECT:
			return CmdZone.apply_zone(state, cmd)
		DEZONE_RECT:
			return CmdZone.apply_dezone(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.apply(state, cmd)
		POWER_LINE:
			return CmdNet.apply(state, cmd)
		SET_TAX:
			Economy.set_tax_rate(state, int(cmd["rate"]))
		SET_SPEED:
			state.speed = int(cmd["speed"])
	return Rect2i()

## Total $ cost the command would charge right now (for previews and validation).
static func cost(state: CityState, cmd: Dictionary) -> int:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return _road_cost(state, road_path(cmd))
		BULLDOZE_RECT:
			return _bulldoze_cost(state, cmd_rect(cmd))
		ZONE_RECT:
			return CmdZone.zone_cost(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.build_cost(state, cmd)
		POWER_LINE:
			return CmdNet.line_cost(state, cmd)
	return 0

## validate + apply in one go; returns the reason on failure ("" on success).
static func try_apply(state: CityState, cmd: Dictionary) -> String:
	var err := validate(state, cmd)
	if err == "":
		apply(state, cmd)
	return err

# --- Helpers -------------------------------------------------------------------
static func cmd_rect(cmd: Dictionary) -> Rect2i:
	return Rect2i(int(cmd.get("x", 0)), int(cmd.get("y", 0)), int(cmd.get("w", 0)), int(cmd.get("h", 0)))

## Normalised rect from two corner tiles (inclusive), as used by drag tools.
static func rect_from_corners(a: Vector2i, b: Vector2i) -> Rect2i:
	var p := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	return Rect2i(p, Vector2i(absi(a.x - b.x) + 1, absi(a.y - b.y) + 1))

## Tiles of a straight or L-shaped line from a to b (inclusive, no duplicates).
static func line_path(a: Vector2i, b: Vector2i, vertical_first: bool = false) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var corner := Vector2i(a.x, b.y) if vertical_first else Vector2i(b.x, a.y)
	_append_segment(out, a, corner)
	_append_segment(out, corner, b)
	return out

static func road_path(cmd: Dictionary) -> Array[Vector2i]:
	return line_path(Vector2i(int(cmd.get("ax", 0)), int(cmd.get("ay", 0))),
		Vector2i(int(cmd.get("bx", 0)), int(cmd.get("by", 0))), bool(cmd.get("vertical_first", false)))

static func path_bounds(path: Array[Vector2i]) -> Rect2i:
	if path.is_empty():
		return Rect2i()
	var r := Rect2i(path[0], Vector2i.ONE)
	for p in path:
		r = r.expand(p).merge(Rect2i(p, Vector2i.ONE))
	return r

static func _append_segment(out: Array[Vector2i], from: Vector2i, to: Vector2i) -> void:
	var step := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	var p := from
	while true:
		if out.is_empty() or out[out.size() - 1] != p:
			out.append(p)
		if p == to:
			break
		p += step

static func check_funds(state: CityState, c: int) -> String:
	return "" if c <= state.money else "Not enough money (need $%d)" % c

# --- road_line -------------------------------------------------------------------
static func _validate_road_line(state: CityState, cmd: Dictionary) -> String:
	var path := road_path(cmd)
	var g := state.grid
	for p in path:
		if not g.in_bounds_v(p):
			return "Out of bounds"
		if g.get_terrain(p.x, p.y) == Defs.Terrain.WATER:
			return "Can't build roads on water"
		if g.get_building(p.x, p.y) != 0:
			return "Blocked by a building"
	if _road_cost(state, path) == 0:
		return "Road already there"
	return check_funds(state, _road_cost(state, path))

static func _road_cost(state: CityState, path: Array[Vector2i]) -> int:
	var g := state.grid
	var c := 0
	for p in path:
		if not g.in_bounds_v(p) or g.get_net(p.x, p.y) == Defs.Net.ROAD:
			continue
		c += Defs.COST_ROAD
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			c += Defs.COST_TREE_CLEAR
	return c

static func _apply_road_line(state: CityState, cmd: Dictionary) -> Rect2i:
	var path := road_path(cmd)
	state.money -= _road_cost(state, path)
	var g := state.grid
	for p in path:
		g.set_net(p.x, p.y, Defs.Net.ROAD)
		g.set_zone(p.x, p.y, Defs.Zone.NONE)
		if g.get_terrain(p.x, p.y) == Defs.Terrain.TREES:
			g.set_terrain(p.x, p.y, Defs.Terrain.GRASS)
	# Neighbours' road masks change too, so grow the dirty rect by one.
	return g.clip(path_bounds(path).grow(1))

# --- bulldoze_rect -------------------------------------------------------------
static func _validate_bulldoze(state: CityState, cmd: Dictionary) -> String:
	var r := state.grid.clip(cmd_rect(cmd))
	if r.size.x <= 0 or r.size.y <= 0:
		return "Out of bounds"
	if not _has_anything(state, r):
		return "Nothing to bulldoze"
	return check_funds(state, _bulldoze_cost(state, r))

static func _has_anything(state: CityState, r: Rect2i) -> bool:
	var g := state.grid
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_net(x, y) != Defs.Net.NONE or g.get_building(x, y) != 0 \
					or g.get_zone(x, y) != Defs.Zone.NONE or g.get_terrain(x, y) == Defs.Terrain.TREES:
				return true
	return false

## Building ids touched by rect r.
static func buildings_in(state: CityState, r: Rect2i) -> Array[int]:
	var ids: Array[int] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var id: int = state.grid.get_building(x, y)
			if id != 0 and not ids.has(id):
				ids.append(id)
	return ids

## $2 per tile that holds a road/line/tree, plus $2 per tile of each building touched.
static func _bulldoze_cost(state: CityState, r: Rect2i) -> int:
	var g := state.grid
	r = g.clip(r)
	var tiles := 0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g.get_building(x, y) == 0 and (g.get_net(x, y) != Defs.Net.NONE \
					or g.get_terrain(x, y) == Defs.Terrain.TREES):
				tiles += 1
	for id in buildings_in(state, r):
		var br := state.building_rect(id)
		tiles += br.size.x * br.size.y
	return tiles * Defs.COST_BULLDOZE

static func _apply_bulldoze(state: CityState, cmd: Dictionary) -> Rect2i:
	var g := state.grid
	var r := g.clip(cmd_rect(cmd))
	state.money -= _bulldoze_cost(state, r)
	var changed := r
	for id in buildings_in(state, r):
		changed = changed.merge(state.remove_building(id))
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			g.set_net(x, y, Defs.Net.NONE)
			g.set_zone(x, y, Defs.Zone.NONE)
			if g.get_terrain(x, y) == Defs.Terrain.TREES:
				g.set_terrain(x, y, Defs.Terrain.GRASS)
	return g.clip(changed.grow(1))
