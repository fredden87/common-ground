# layer: sim
class_name CommandUtil
extends RefCounted
## Helpers shared by the command classes: rectangles, drag paths, funds and buildings in an area.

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

## Building ids touched by rect r.
static func buildings_in(state: CityState, r: Rect2i) -> Array[int]:
	var ids: Array[int] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var id: int = state.grid.get_building(x, y)
			if id != 0 and not ids.has(id):
				ids.append(id)
	return ids
