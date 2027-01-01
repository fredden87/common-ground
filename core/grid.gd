# layer: sim
class_name Grid
extends RefCounted
## Tile layers stored as flat packed arrays, index = y * width + x.

const DIRS4: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const DIRS8: Array[Vector2i] = [
	Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
	Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
]

var width: int
var height: int
var terrain: PackedByteArray  ## Defs.Terrain
var net: PackedByteArray      ## Defs.Net (road / power line)
var zone: PackedByteArray     ## Defs.Zone
var building: PackedInt32Array  ## building id, 0 = none
var power: PackedByteArray    ## 1 = powered (derived by Utilities)
var water: PackedByteArray    ## 1 = watered (derived by Utilities)

func _init(w: int = Defs.MAP_SIZE, h: int = Defs.MAP_SIZE) -> void:
	width = w
	height = h
	var n: int = w * h
	terrain = PackedByteArray(); terrain.resize(n)
	net = PackedByteArray(); net.resize(n)
	zone = PackedByteArray(); zone.resize(n)
	building = PackedInt32Array(); building.resize(n)
	power = PackedByteArray(); power.resize(n)
	water = PackedByteArray(); water.resize(n)

func size() -> int:
	return width * height

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height

func in_bounds_v(p: Vector2i) -> bool:
	return in_bounds(p.x, p.y)

func idx(x: int, y: int) -> int:
	return y * width + x

func pos(i: int) -> Vector2i:
	return Vector2i(i % width, i / width)

func rect() -> Rect2i:
	return Rect2i(0, 0, width, height)

## Clip a rect to the map bounds.
func clip(r: Rect2i) -> Rect2i:
	return r.intersection(rect())

func get_terrain(x: int, y: int) -> int: return terrain[idx(x, y)]
func set_terrain(x: int, y: int, v: int) -> void: terrain[idx(x, y)] = v
func get_net(x: int, y: int) -> int: return net[idx(x, y)]
func set_net(x: int, y: int, v: int) -> void: net[idx(x, y)] = v
func get_zone(x: int, y: int) -> int: return zone[idx(x, y)]
func set_zone(x: int, y: int, v: int) -> void: zone[idx(x, y)] = v
func get_building(x: int, y: int) -> int: return building[idx(x, y)]
func set_building(x: int, y: int, v: int) -> void: building[idx(x, y)] = v
func is_powered(x: int, y: int) -> bool: return power[idx(x, y)] != 0
func is_watered(x: int, y: int) -> bool: return water[idx(x, y)] != 0

func is_road(x: int, y: int) -> bool:
	return in_bounds(x, y) and net[idx(x, y)] == Defs.Net.ROAD

func is_water(x: int, y: int) -> bool:
	return in_bounds(x, y) and terrain[idx(x, y)] == Defs.Terrain.WATER

## In-bounds orthogonal neighbours.
func neighbours4(x: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS4:
		if in_bounds(x + d.x, y + d.y):
			out.append(Vector2i(x + d.x, y + d.y))
	return out

## In-bounds neighbours including diagonals.
func neighbours8(x: int, y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in DIRS8:
		if in_bounds(x + d.x, y + d.y):
			out.append(Vector2i(x + d.x, y + d.y))
	return out

## 4-bit road connectivity mask: bit0=E(+x), bit1=S(+y), bit2=W(-x), bit3=N(-y).
func road_mask(x: int, y: int) -> int:
	var m: int = 0
	for i in DIRS4.size():
		if is_road(x + DIRS4[i].x, y + DIRS4[i].y):
			m |= 1 << i
	return m

## True if any tile within Manhattan distance `dist` is a road.
func road_within(x: int, y: int, dist: int) -> bool:
	for dy in range(-dist, dist + 1):
		var span: int = dist - absi(dy)
		for dx in range(-span, span + 1):
			if is_road(x + dx, y + dy):
				return true
	return false

## True if any tile on the outer edge (orthogonally adjacent) of rect r is a road.
func rect_touches_road(r: Rect2i) -> bool:
	for x in range(r.position.x, r.end.x):
		if is_road(x, r.position.y - 1) or is_road(x, r.end.y):
			return true
	for y in range(r.position.y, r.end.y):
		if is_road(r.position.x - 1, y) or is_road(r.end.x, y):
			return true
	return false

## True if any tile orthogonally adjacent to rect r is water.
func rect_touches_water(r: Rect2i) -> bool:
	for x in range(r.position.x, r.end.x):
		if is_water(x, r.position.y - 1) or is_water(x, r.end.y):
			return true
	for y in range(r.position.y, r.end.y):
		if is_water(r.position.x - 1, y) or is_water(r.end.x, y):
			return true
	return false

func duplicate_grid() -> Grid:
	var g := Grid.new(width, height)
	g.terrain = terrain.duplicate()
	g.net = net.duplicate()
	g.zone = zone.duplicate()
	g.building = building.duplicate()
	g.power = power.duplicate()
	g.water = water.duplicate()
	return g

## Stable hex digest of every layer (MD5; order fixed).
func checksum() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(PackedInt32Array([width, height]).to_byte_array())
	ctx.update(terrain)
	ctx.update(net)
	ctx.update(zone)
	ctx.update(building.to_byte_array())
	ctx.update(power)
	ctx.update(water)
	return ctx.finish().hex_encode()
