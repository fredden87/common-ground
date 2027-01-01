class_name RoadView
extends Node3D
## Draws roads and power lines as one mesh per 16×16 chunk, from Grid.net. A tile is cut
## into a 3×3 of cells: centre + connected arms are asphalt, everything else sidewalk,
## which yields end, straight, corner, T and cross shapes from the same code.

const SIDEWALK: float = 0.6        ## width of the sidewalk strip inside a tile
const ASPHALT_Y: float = 0.06
const SIDEWALK_Y: float = 0.16
const MARK_Y: float = 0.08
const MARK_HALF: float = 0.06
const DASH_LEN: float = 0.62
const EDGE_INSET: float = 0.14     ## solid edge line, measured from the curb
const EDGE_HALF: float = 0.035
const ZEBRA_WIDTH: float = 0.26
const ZEBRA_STEP: float = 0.5
const POLE_HEIGHT: float = 5.4
const WIRE_HALF: float = 0.05

## Vertex alpha tells road.gdshader the surface: asphalt, sidewalk, or anything else.
const KIND_ASPHALT: float = 0.2
const KIND_SIDEWALK: float = 0.5
const STOP_LINE_INSET: float = 0.08
const STOP_LINE_DEPTH: float = 0.16
const MANHOLE_HALF: float = 0.22

const COL_ASPHALT := Color(0.27, 0.27, 0.285, KIND_ASPHALT)
const COL_JUNCTION := Color(0.24, 0.24, 0.255, KIND_ASPHALT)
const COL_MANHOLE := Color(0.14, 0.14, 0.15, KIND_ASPHALT)
const COL_SIDEWALK := Color(0.82, 0.78, 0.68, KIND_SIDEWALK)
const COL_CURB := Color(0.66, 0.63, 0.56)
const COL_MARK := Color(0.96, 0.95, 0.88)
const COL_POLE := Color(0.40, 0.31, 0.24)
const COL_WIRE := Color(0.20, 0.19, 0.19)

const E: int = 1
const S: int = 2
const W: int = 4
const N: int = 8

var _chunks: Dictionary = {}  ## Vector2i -> MeshInstance3D
var _snapshot := PackedByteArray()
var _dirty: Dictionary = {}
var _material: ShaderMaterial

func _ready() -> void:
	_material = ShaderMaterial.new()
	_material.shader = load("res://features/roads/road.gdshader")
	GameSession.city_changed.connect(_on_city_changed)
	GameSession.tiles_changed.connect(_on_tiles_changed)

func _on_city_changed() -> void:
	for inst: MeshInstance3D in _chunks.values():
		inst.queue_free()
	_chunks.clear()
	_dirty.clear()
	var g: Grid = GameSession.state.grid
	_snapshot = g.net.duplicate()
	for cy in range(0, ceili(float(g.height) / Defs.CHUNK_SIZE)):
		for cx in range(0, ceili(float(g.width) / Defs.CHUNK_SIZE)):
			_rebuild(g, Vector2i(cx, cy))

func _on_tiles_changed(rect: Rect2i) -> void:
	var g: Grid = GameSession.state.grid
	for c in changed_chunks(_snapshot, g, rect):
		_dirty[c] = true

func _process(_delta: float) -> void:
	if _dirty.is_empty():
		return
	var g: Grid = GameSession.state.grid
	for c: Vector2i in _dirty:
		_rebuild(g, c)
	_dirty.clear()

func _rebuild(g: Grid, chunk: Vector2i) -> void:
	var mesh := build_chunk(g, chunk)
	if mesh == null:
		if _chunks.has(chunk):
			_chunks[chunk].queue_free()
			_chunks.erase(chunk)
		return
	if not _chunks.has(chunk):
		var inst := MeshInstance3D.new()
		inst.material_override = _material
		add_child(inst)
		_chunks[chunk] = inst
	_chunks[chunk].mesh = mesh

# --- Change tracking (unit-tested) -----------------------------------------------------
## Chunks to rebuild for rect, updating `snapshot` in place. Growth reports big dirty rects
## on most ticks, so this compares against the snapshot rather than trusting the rect. A
## changed tile also dirties its neighbours' chunks, whose road shapes depend on it.
static func changed_chunks(snapshot: PackedByteArray, g: Grid, rect: Rect2i) -> Array[Vector2i]:
	var out: Dictionary = {}
	var r := g.clip(rect)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := g.idx(x, y)
			if snapshot[i] == g.net[i]:
				continue
			snapshot[i] = g.net[i]
			out[Vector2i(x, y) / Defs.CHUNK_SIZE] = true
			for p in g.neighbours4(x, y):
				out[p / Defs.CHUNK_SIZE] = true
	var chunks: Array[Vector2i] = []
	chunks.assign(out.keys())
	return chunks

# --- Geometry --------------------------------------------------------------------------
## Mask of neighbours this road connects to (see Grid.road_mask for the bits).
static func arms(mask: int) -> Array[int]:
	var out: Array[int] = []
	for bit in [E, S, W, N]:
		if mask & bit:
			out.append(bit)
	return out

## Mesh for one chunk, or null if it holds no roads or lines.
static func build_chunk(g: Grid, chunk: Vector2i) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var x0: int = chunk.x * Defs.CHUNK_SIZE
	var y0: int = chunk.y * Defs.CHUNK_SIZE
	for y in range(y0, mini(y0 + Defs.CHUNK_SIZE, g.height)):
		for x in range(x0, mini(x0 + Defs.CHUNK_SIZE, g.width)):
			match g.get_net(x, y):
				Defs.Net.ROAD:
					_road_tile(st, g, x, y)
					any = true
				Defs.Net.POWER_LINE:
					_line_tile(st, g, x, y)
					any = true
	return st.commit() if any else null

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	st.set_color(col)
	st.set_normal(n)
	# Godot's front faces are clockwise, i.e. the winding's cross product points inward.
	var order: Array = [a, b, c, a, c, d] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b, a, d, c]
	for v in order:
		st.add_vertex(v)

static func _flat(st: SurfaceTool, r: Rect2, y: float, col: Color) -> void:
	_quad(st, Vector3(r.position.x, y, r.position.y), Vector3(r.end.x, y, r.position.y),
		Vector3(r.end.x, y, r.end.y), Vector3(r.position.x, y, r.end.y), Vector3.UP, col)

## Vertical curb from y0 to y1 along the segment a→b (XZ), facing n.
static func _wall(st: SurfaceTool, a: Vector2, b: Vector2, y0: float, y1: float, n: Vector3, col: Color) -> void:
	_quad(st, Vector3(a.x, y1, a.y), Vector3(b.x, y1, b.y), Vector3(b.x, y0, b.y), Vector3(a.x, y0, a.y), n, col)

static func _road_tile(st: SurfaceTool, g: Grid, x: int, y: int) -> void:
	var t: float = Defs.TILE_SIZE
	var s: float = SIDEWALK
	var mask := g.road_mask(x, y)
	var o := Vector2(x, y) * t
	var cuts: Array[float] = [0.0, s, t - s, t]
	# Cell (cx, cy): which arm, if any, this cell belongs to.
	var arm_of := {Vector2i(2, 1): E, Vector2i(1, 2): S, Vector2i(0, 1): W, Vector2i(1, 0): N}
	var is_asphalt := func(c: Vector2i) -> bool:
		return c == Vector2i(1, 1) or (arm_of.has(c) and (mask & arm_of[c]) != 0)
	for cy in 3:
		for cx in 3:
			var cell := Vector2i(cx, cy)
			var r := Rect2(o + Vector2(cuts[cx], cuts[cy]),
				Vector2(cuts[cx + 1] - cuts[cx], cuts[cy + 1] - cuts[cy]))
			if is_asphalt.call(cell):
				_flat(st, r, ASPHALT_Y, COL_JUNCTION if arms(mask).size() >= 3 else COL_ASPHALT)
				continue
			_flat(st, r, SIDEWALK_Y, COL_SIDEWALK)
			# Curbs: only where this sidewalk cell actually steps down.
			for d in Grid.DIRS4:
				var other: Vector2i = cell + d
				var inside := other.x >= 0 and other.y >= 0 and other.x < 3 and other.y < 3
				if inside and not is_asphalt.call(other):
					continue
				if not inside and g.is_road(x + d.x, y + d.y):
					continue
				var bottom: float = ASPHALT_Y if inside else 0.0
				_curb(st, r, d, bottom)
	_markings(st, mask, o)

static func _curb(st: SurfaceTool, r: Rect2, d: Vector2i, bottom: float) -> void:
	var tl := r.position
	var br := r.end
	var n := Vector3(d.x, 0.0, d.y)
	if d.x > 0:
		_wall(st, Vector2(br.x, tl.y), br, bottom, SIDEWALK_Y, n, COL_CURB)
	elif d.x < 0:
		_wall(st, tl, Vector2(tl.x, br.y), bottom, SIDEWALK_Y, n, COL_CURB)
	elif d.y > 0:
		_wall(st, Vector2(tl.x, br.y), br, bottom, SIDEWALK_Y, n, COL_CURB)
	else:
		_wall(st, tl, Vector2(br.x, tl.y), bottom, SIDEWALK_Y, n, COL_CURB)

static func _markings(st: SurfaceTool, mask: int, o: Vector2) -> void:
	var t: float = Defs.TILE_SIZE
	var c := o + Vector2(t, t) * 0.5
	var h: float = MARK_HALF
	var count := arms(mask).size()
	if mask == (E | W) or mask == (N | S):
		_edge_lines(st, mask, o)
	elif count >= 3:
		for bit in arms(mask):
			_crosswalk(st, bit, o)
			_stop_line(st, bit, o)
		var mid := c - Vector2(MANHOLE_HALF, MANHOLE_HALF)
		_flat(st, Rect2(mid + Vector2(0.55, 0.42), Vector2(MANHOLE_HALF, MANHOLE_HALF) * 2.0), MARK_Y, COL_MANHOLE)
	if mask == (E | W):
		for i in 2:
			_flat(st, Rect2(o.x + 0.5 + i * 2.0 - DASH_LEN * 0.5 + 0.5, c.y - h, DASH_LEN, h * 2.0), MARK_Y, COL_MARK)
	elif mask == (N | S):
		for i in 2:
			_flat(st, Rect2(c.x - h, o.y + 0.5 + i * 2.0 - DASH_LEN * 0.5 + 0.5, h * 2.0, DASH_LEN), MARK_Y, COL_MARK)
	elif count == 2:  # corner: a solid line round the bend
		_flat(st, Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0), MARK_Y, COL_MARK)
		for bit in arms(mask):
			_flat(st, _arm_rect(bit, c, h), MARK_Y, COL_MARK)
	elif count == 1:  # dead end: stop short of the sidewalk
		_flat(st, _arm_rect(mask, c, h), MARK_Y, COL_MARK)
	# T and cross junctions stay clear.

## Thin solid lines along both curbs of a straight tile.
static func _edge_lines(st: SurfaceTool, mask: int, o: Vector2) -> void:
	var t: float = Defs.TILE_SIZE
	var h: float = EDGE_HALF
	for off: float in [SIDEWALK + EDGE_INSET, t - SIDEWALK - EDGE_INSET]:
		if mask == (E | W):
			_flat(st, Rect2(o.x, o.y + off - h, t, h * 2.0), MARK_Y, COL_MARK)
		else:
			_flat(st, Rect2(o.x + off - h, o.y, h * 2.0, t), MARK_Y, COL_MARK)

## Zebra stripes across the arm cell at the junction's edge on the arm's side.
static func _crosswalk(st: SurfaceTool, bit: int, o: Vector2) -> void:
	var t: float = Defs.TILE_SIZE
	var s: float = SIDEWALK
	var stripes: int = floori((t - s * 2.0) / ZEBRA_STEP)
	for i in stripes:
		var along: float = s + 0.12 + i * ZEBRA_STEP
		match bit:
			E: _flat(st, Rect2(o.x + t - s + 0.06, o.y + along, s - 0.12, ZEBRA_WIDTH), MARK_Y, COL_MARK)
			W: _flat(st, Rect2(o.x + 0.06, o.y + along, s - 0.12, ZEBRA_WIDTH), MARK_Y, COL_MARK)
			S: _flat(st, Rect2(o.x + along, o.y + t - s + 0.06, ZEBRA_WIDTH, s - 0.12), MARK_Y, COL_MARK)
			_: _flat(st, Rect2(o.x + along, o.y + 0.06, ZEBRA_WIDTH, s - 0.12), MARK_Y, COL_MARK)

## Solid bar across the road just inside the zebra, where traffic waits.
static func _stop_line(st: SurfaceTool, bit: int, o: Vector2) -> void:
	var t: float = Defs.TILE_SIZE
	var s: float = SIDEWALK
	var near: float = s + STOP_LINE_INSET
	var span: float = t - s * 2.0 - 0.16
	var d: float = STOP_LINE_DEPTH
	match bit:
		E: _flat(st, Rect2(o.x + t - near - d, o.y + s + 0.08, d, span), MARK_Y, COL_MARK)
		W: _flat(st, Rect2(o.x + near, o.y + s + 0.08, d, span), MARK_Y, COL_MARK)
		S: _flat(st, Rect2(o.x + s + 0.08, o.y + t - near - d, span, d), MARK_Y, COL_MARK)
		_: _flat(st, Rect2(o.x + s + 0.08, o.y + near, span, d), MARK_Y, COL_MARK)

## Centre line from the tile centre out to the edge on the arm's side.
static func _arm_rect(bit: int, c: Vector2, h: float) -> Rect2:
	var half: float = Defs.TILE_SIZE * 0.5
	match bit:
		E: return Rect2(c.x, c.y - h, half, h * 2.0)
		W: return Rect2(c.x - half, c.y - h, half, h * 2.0)
		S: return Rect2(c.x - h, c.y, h * 2.0, half)
	return Rect2(c.x - h, c.y - half, h * 2.0, half)

static func _line_tile(st: SurfaceTool, g: Grid, x: int, y: int) -> void:
	var c := Vector3((x + 0.5) * Defs.TILE_SIZE, 0.0, (y + 0.5) * Defs.TILE_SIZE)
	var pole := BoxMesh.new()
	pole.size = Vector3(0.28, POLE_HEIGHT, 0.28)
	MeshUtil.add(st, pole, Transform3D(Basis.IDENTITY, c + Vector3.UP * POLE_HEIGHT * 0.5), COL_POLE)
	var arm := BoxMesh.new()
	arm.size = Vector3(1.6, 0.16, 0.16)
	MeshUtil.add(st, arm, Transform3D(Basis.IDENTITY, c + Vector3.UP * (POLE_HEIGHT - 0.3)), COL_POLE)
	# One wire towards E and S only, so a shared span is drawn once.
	var wy: float = POLE_HEIGHT - 0.2
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		if not g.in_bounds(x + d.x, y + d.y) or g.get_net(x + d.x, y + d.y) == Defs.Net.NONE:
			continue
		var along := Vector2(d) * Defs.TILE_SIZE
		var w: float = WIRE_HALF
		var rect := Rect2(c.x - w, c.z - w, along.x + w * 2.0, along.y + w * 2.0)
		_flat(st, rect, wy, COL_WIRE)
