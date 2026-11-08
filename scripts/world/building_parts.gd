class_name BuildingParts
extends RefCounted
## Low-level pieces for procedural buildings. Holds the two open surfaces (body + glass)
## of the mesh being built, all relative to the footprint's centre at ground level.

## Surface styles, stored in UV.x for building_body.gdshader.
const STYLE_PROP: int = 0
const STYLE_PLASTER: int = 1
const STYLE_BRICK: int = 2
const STYLE_PANEL: int = 3
const STYLE_METAL: int = 4
const STYLE_TILE: int = 5
const CHAMFER: float = 0.07  ## vertical corners are cut so they catch the light

var body := SurfaceTool.new()
var glass := SurfaceTool.new()
var rng := RandomNumberGenerator.new()          ## shapes: identical at every level of detail
var prop_rng := RandomNumberGenerator.new()     ## small props, which far meshes leave out
var window_rng := RandomNumberGenerator.new()
var detail: bool = true                         ## false builds the simple far-view mesh
var has_glass: bool = false
var window_fill: float = 0.6  ## share of each column that is glass
var _roof_style: int = STYLE_PROP

func _init(seed_value: int, full_detail: bool = true) -> void:
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	glass.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = seed_value
	prop_rng.seed = seed_value + 1
	window_rng.seed = seed_value + 2
	detail = full_detail

## Axis-aligned box standing on y0 and centred on `at` (XZ).
func box(at: Vector2, y0: float, size: Vector3, col: Color, style: int = STYLE_PROP) -> void:
	var m := BoxMesh.new()
	m.size = size
	MeshUtil.add(body, m, Transform3D(Basis.IDENTITY, Vector3(at.x, y0 + size.y * 0.5, at.y)), col, Vector2(style, 0.0))

## A building's walls: a box with cut corners and a surface style. Far meshes use a plain box.
func wall(at: Vector2, y0: float, size: Vector3, col: Color, style: int = STYLE_PLASTER) -> void:
	if not detail:
		box(at, y0, size, col, style)
		return
	var hx: float = size.x * 0.5
	var hz: float = size.z * 0.5
	var c: float = CHAMFER
	var ring: Array[Vector2] = [Vector2(hx - c, -hz), Vector2(hx, -hz + c), Vector2(hx, hz - c), Vector2(hx - c, hz),
		Vector2(-hx + c, hz), Vector2(-hx, hz - c), Vector2(-hx, -hz + c), Vector2(-hx + c, -hz)]
	var y1: float = y0 + size.y
	var centre := Vector3(at.x, y1, at.y)
	for i in ring.size():
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % ring.size()]
		var n := Vector3(b.y - a.y, 0.0, a.x - b.x).normalized()
		var a0 := Vector3(at.x + a.x, y0, at.y + a.y)
		var b0 := Vector3(at.x + b.x, y0, at.y + b.y)
		var a1 := Vector3(a0.x, y1, a0.z)
		var b1 := Vector3(b0.x, y1, b0.z)
		_face(a0, b0, b1, n, col, style)
		_face(a0, b1, a1, n, col, style)
		_face(centre, a1, b1, Vector3.UP, col, STYLE_PROP)

## One flat triangle facing n, wound clockwise as Godot expects.
func _face(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, style: int) -> void:
	var verts: Array = [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	body.set_color(col)
	body.set_uv(Vector2(style, 0.0))
	body.set_normal(n)
	for v in verts:
		body.add_vertex(v)

func cylinder(at: Vector2, y0: float, r_bottom: float, r_top: float, h: float, col: Color, segments: int = 10) -> void:
	var m := CylinderMesh.new()
	m.bottom_radius = r_bottom
	m.top_radius = r_top
	m.height = h
	m.radial_segments = segments
	m.rings = 1
	MeshUtil.add(body, m, Transform3D(Basis.IDENTITY, Vector3(at.x, y0 + h * 0.5, at.y)), col, Vector2.ZERO)

func blob(at: Vector2, y0: float, r: float, h: float, col: Color) -> void:
	MeshUtil.add(body, MeshUtil.blob(r, h), Transform3D(Basis.IDENTITY, Vector3(at.x, y0 + h * 0.5, at.y)), col, Vector2.ZERO)

func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < -0.001 or (is_zero_approx(n.y) and n.dot(((a + b + c) / 3.0) * Vector3(1, 0, 1)) < 0.0):
		n = -n
	# Godot's front faces are clockwise, i.e. the winding's cross product points inward.
	var verts: Array = [a, b, c] if (b - a).cross(c - a).dot(n) < 0.0 else [a, c, b]
	body.set_color(col)
	body.set_uv(Vector2(_roof_style, 0.0))
	body.set_normal(n)
	for v in verts:
		body.add_vertex(v)

## Pitched roof, ridge along X, with gable ends filled in `wall`.
func gable(at: Vector2, y: float, w: float, d: float, h: float, roof: Color, wall: Color, overhang: float = 0.18) -> void:
	var hw: float = w * 0.5 + overhang
	var hd: float = d * 0.5 + overhang
	var x := at.x
	var z := at.y
	var ridge_a := Vector3(x - hw, y + h, z)
	var ridge_b := Vector3(x + hw, y + h, z)
	var pa := Vector3(x - hw, y, z - hd)
	var pb := Vector3(x + hw, y, z - hd)
	var pc := Vector3(x + hw, y, z + hd)
	var pd := Vector3(x - hw, y, z + hd)
	_roof_style = STYLE_TILE
	_tri(pa, pb, ridge_b, roof); _tri(pa, ridge_b, ridge_a, roof)
	_tri(pc, pd, ridge_a, roof.darkened(0.08)); _tri(pc, ridge_a, ridge_b, roof.darkened(0.08))
	_roof_style = STYLE_PLASTER
	var inset: float = overhang
	var ga := Vector3(x - hw + inset, y, z - hd + inset)
	var gd := Vector3(x - hw + inset, y, z + hd - inset)
	var gb := Vector3(x + hw - inset, y, z - hd + inset)
	var gc := Vector3(x + hw - inset, y, z + hd - inset)
	_tri(ga, gd, Vector3(ridge_a.x + inset, ridge_a.y - inset, z), wall)
	_tri(gb, gc, Vector3(ridge_b.x - inset, ridge_b.y - inset, z), wall)
	_roof_style = STYLE_PROP

## Hipped roof: slopes on all four sides, ridge along the longer axis.
func hip(at: Vector2, y: float, w: float, d: float, h: float, roof: Color, overhang: float = 0.16) -> void:
	var hw: float = w * 0.5 + overhang
	var hd: float = d * 0.5 + overhang
	var inset: float = minf(hw, hd)
	var top := Vector3(at.x, y + h, at.y)
	var r_a := top - Vector3(hw - inset, 0.0, 0.0) if hw >= hd else top - Vector3(0.0, 0.0, hd - inset)
	var r_b := top + Vector3(hw - inset, 0.0, 0.0) if hw >= hd else top + Vector3(0.0, 0.0, hd - inset)
	var nw := Vector3(at.x - hw, y, at.y - hd)
	var ne := Vector3(at.x + hw, y, at.y - hd)
	var se := Vector3(at.x + hw, y, at.y + hd)
	var sw := Vector3(at.x - hw, y, at.y + hd)
	var shade: Color = roof.darkened(0.08)
	_roof_style = STYLE_TILE
	if hw >= hd:
		_tri(nw, ne, r_b, roof); _tri(nw, r_b, r_a, roof)
		_tri(se, sw, r_a, shade); _tri(se, r_a, r_b, shade)
		_tri(ne, se, r_b, shade); _tri(sw, nw, r_a, roof)
	else:
		_tri(ne, se, r_b, roof); _tri(ne, r_b, r_a, roof)
		_tri(sw, nw, r_a, shade); _tri(sw, r_a, r_b, shade)
		_tri(nw, ne, r_a, roof); _tri(se, sw, r_b, shade)
	_roof_style = STYLE_PROP
	# Underside, so the overhang isn't see-through from low angles.
	box(at, y - 0.02, Vector3(hw * 2.0, 0.02, hd * 2.0), roof.darkened(0.3))

## Rows of windows on all four walls of a box standing on y0.
func windows(at: Vector2, y0: float, size: Vector3, floors: int, cols: int, col: Color, lit_chance: float = 0.55) -> void:
	if not detail:  # far away, half the rows and columns of larger panes look the same
		floors = ceili(floors * 0.5)
		cols = ceili(cols * 0.5)
	var fh: float = size.y / floors
	var win_h: float = fh * 0.55
	var hx: float = size.x * 0.5 + 0.015
	var hz: float = size.z * 0.5 + 0.015
	for face in 4:
		var along_x: bool = face < 2
		var span: float = size.x if along_x else size.z
		var cw: float = span / cols
		var win_w: float = cw * window_fill
		for f in floors:
			var y: float = y0 + fh * (f + 0.5) - win_h * 0.5
			for c in cols:
				var t: float = -span * 0.5 + cw * (c + 0.5)
				var lit: bool = window_rng.randf() < lit_chance
				var a: Vector3
				var along: Vector3
				var n: Vector3
				match face:
					0: a = Vector3(at.x + t, y, at.y + hz); along = Vector3.RIGHT; n = Vector3.BACK
					1: a = Vector3(at.x + t, y, at.y - hz); along = Vector3.RIGHT; n = Vector3.FORWARD
					2: a = Vector3(at.x + hx, y, at.y + t); along = Vector3.BACK; n = Vector3.RIGHT
					_: a = Vector3(at.x - hx, y, at.y + t); along = Vector3.BACK; n = Vector3.LEFT
				_window(a - along * win_w * 0.5, along * win_w, Vector3.UP * win_h, n,
					Color(col.r, col.g, col.b, 1.0 if lit else 0.0))

func _window(o: Vector3, u: Vector3, v: Vector3, n: Vector3, col: Color) -> void:
	has_glass = true
	glass.set_color(col)
	glass.set_uv(Vector2(window_rng.randf(), 0.0))  # staggers when it lights up at night
	glass.set_normal(n)
	if u.cross(v).dot(n) > 0.0:  # keep front faces clockwise from outside
		var t := u
		u = v
		v = t
	for p in [o, o + u, o + u + v, o, o + u + v, o + v]:
		glass.add_vertex(p)

func commit(body_mat: Material, glass_mat: Material) -> ArrayMesh:
	var m := body.commit()
	m.surface_set_material(0, body_mat)
	if has_glass:
		glass.commit(m)
		m.surface_set_material(1, glass_mat)
	return m
