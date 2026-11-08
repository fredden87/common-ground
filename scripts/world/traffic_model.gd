class_name TrafficModel
extends RefCounted
## Things that travel along the road network, tile by tile. Decoration only: it reads the
## grid, never affects the simulation, and needs no syncing between players.

class Agent:
	var tile: Vector2i
	var in_dir: int      ## index into Grid.DIRS4: the way it was heading on entering this tile
	var out_dir: int     ## the way it will leave
	var t: float         ## progress across the tile, 0..1
	var look: int        ## stable random, picks paint and model

const STRAIGHT_CHANCE: float = 0.7

var agents: Array[Agent] = []
var lane: float                       ## offset to the right of the road's centre line
var speed: float                      ## world units per second
var height: float
var _grid: Grid = null
var _rng := RandomNumberGenerator.new()
var _spawnable: Array[Vector2i] = []

func _init(lane_offset: float, units_per_second: float, y: float, seed_value: int) -> void:
	lane = lane_offset
	speed = units_per_second
	height = y
	_rng.seed = seed_value

## Adopt the current roads: drops agents stranded by bulldozing, then tops up to `target`.
func sync(g: Grid, target: int) -> void:
	_grid = g
	_spawnable.clear()
	for y in g.height:
		for x in g.width:
			if g.is_road(x, y) and g.road_mask(x, y) != 0:
				_spawnable.append(Vector2i(x, y))
	var kept: Array[Agent] = []
	for a in agents:
		if kept.size() < target and g.is_road(a.tile.x, a.tile.y) and g.road_mask(a.tile.x, a.tile.y) != 0:
			var exit_tile: Vector2i = a.tile + Grid.DIRS4[a.out_dir]
			if not g.is_road(exit_tile.x, exit_tile.y):  # position follows the exit: replan only if it's gone
				a.out_dir = _choose(a.tile, a.in_dir)
			kept.append(a)
	agents = kept
	if _spawnable.is_empty():
		agents.clear()
		return
	while agents.size() < target:
		agents.append(_spawn())

func _spawn() -> Agent:
	var a := Agent.new()
	a.tile = _spawnable[_rng.randi_range(0, _spawnable.size() - 1)]
	var heading: Array[int] = _exits(a.tile, -1)
	a.in_dir = heading[_rng.randi_range(0, heading.size() - 1)]
	a.out_dir = _choose(a.tile, a.in_dir)
	a.t = _rng.randf()
	a.look = _rng.randi_range(0, 65535)
	return a

## Directions that lead onto road from `tile`, never straight back against `in_dir`.
func _exits(tile: Vector2i, in_dir: int) -> Array[int]:
	var out: Array[int] = []
	for i in Grid.DIRS4.size():
		if in_dir >= 0 and i == opposite(in_dir):
			continue
		var n: Vector2i = tile + Grid.DIRS4[i]
		if _grid.is_road(n.x, n.y):
			out.append(i)
	return out

func _choose(tile: Vector2i, in_dir: int) -> int:
	var options: Array[int] = _exits(tile, in_dir)
	if options.is_empty():
		return opposite(in_dir)  # dead end: turn round
	if in_dir in options and _rng.randf() < STRAIGHT_CHANCE:
		return in_dir
	return options[_rng.randi_range(0, options.size() - 1)]

func step(delta: float) -> void:
	if _grid == null:
		return
	var advance: float = speed * delta / Defs.TILE_SIZE
	for a in agents:
		a.t += advance
		while a.t >= 1.0:
			a.t -= 1.0
			var next: Vector2i = a.tile + Grid.DIRS4[a.out_dir]
			if _grid.is_road(next.x, next.y):
				a.tile = next
				a.in_dir = a.out_dir
			else:
				a.in_dir = opposite(a.out_dir)
			a.out_dir = _choose(a.tile, a.in_dir)

static func opposite(dir: int) -> int:
	return (dir + 2) % 4

func pose_of(a: Agent) -> Transform3D:
	return pose(a.tile, a.in_dir, a.out_dir, a.t, lane, height)

## Where something is on its tile: a curve from the entry edge to the exit edge, in lane.
static func pose(tile: Vector2i, in_dir: int, out_dir: int, t: float, lane_offset: float, y: float) -> Transform3D:
	var half: float = Defs.TILE_SIZE * 0.5
	var c := (Vector2(tile) + Vector2(0.5, 0.5)) * Defs.TILE_SIZE
	var d_in := Vector2(Grid.DIRS4[in_dir])
	var d_out := Vector2(Grid.DIRS4[out_dir])
	var r_in := Vector2(-d_in.y, d_in.x) * lane_offset
	var r_out := Vector2(-d_out.y, d_out.x) * lane_offset
	var entry: Vector2 = c - d_in * half + r_in
	var exit: Vector2 = c + d_out * half + r_out
	var bend: Vector2 = (entry + exit) * 0.5 if in_dir == out_dir else c + r_in + r_out
	var u: float = 1.0 - t
	var p: Vector2 = entry * u * u + bend * 2.0 * u * t + exit * t * t
	var tangent: Vector2 = (bend - entry) * 2.0 * u + (exit - bend) * 2.0 * t
	if tangent.length_squared() < 0.0001:  # the tip of a dead-end turn-round
		tangent = d_out
	return Transform3D(Basis(Vector3.UP, atan2(tangent.x, tangent.y)), Vector3(p.x, y, p.y))
