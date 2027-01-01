class_name VehicleMeshes
extends RefCounted
## Tiny low-poly road users, nose towards +Z. Vertex alpha flags lamps for vehicle.gdshader;
## car bodies are white so the instance colour becomes their paint.

const WHITE := Color(1.0, 1.0, 1.0, 1.0)
const GLASS := Color(0.09, 0.12, 0.16, 1.0)
const TYRE := Color(0.07, 0.07, 0.08, 1.0)
const HEADLIGHT := Color(1.0, 1.0, 0.9, 0.2)
const TAIL_LIGHT := Color(0.8, 0.1, 0.08, 0.6)
const SKIN := Color(0.86, 0.68, 0.54, 1.0)
const LEGS := Color(0.2, 0.22, 0.3, 1.0)

static func _box(st: SurfaceTool, centre: Vector3, size: Vector3, col: Color) -> void:
	var m := BoxMesh.new()
	m.size = size
	MeshUtil.add(st, m, Transform3D(Basis.IDENTITY, centre), col)

static func _lamps(st: SurfaceTool, half_w: float, y: float, front_z: float, back_z: float) -> void:
	for x: float in [-half_w, half_w]:
		_box(st, Vector3(x, y, front_z), Vector3(0.14, 0.09, 0.03), HEADLIGHT)
		_box(st, Vector3(x, y, back_z), Vector3(0.14, 0.09, 0.03), TAIL_LIGHT)

static func car() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 0.3, 0.0), Vector3(0.74, 0.26, 1.7), WHITE)
	_box(st, Vector3(0.0, 0.55, -0.1), Vector3(0.64, 0.25, 0.86), GLASS)
	_box(st, Vector3(0.0, 0.69, -0.1), Vector3(0.58, 0.04, 0.74), WHITE)
	for x: float in [-0.36, 0.36]:
		for z: float in [-0.52, 0.52]:
			_box(st, Vector3(x, 0.16, z), Vector3(0.1, 0.3, 0.3), TYRE)
	_lamps(st, 0.26, 0.34, 0.86, -0.86)
	return st.commit()

static func truck() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 0.62, 0.86), Vector3(0.8, 0.84, 0.74), Color(0.78, 0.3, 0.22, 1.0))
	_box(st, Vector3(0.0, 0.78, 1.24), Vector3(0.68, 0.32, 0.02), GLASS)
	_box(st, Vector3(0.0, 0.84, -0.42), Vector3(0.86, 1.24, 1.9), Color(0.86, 0.84, 0.78, 1.0))
	for x: float in [-0.38, 0.38]:
		for z: float in [-1.0, 0.0, 0.92]:
			_box(st, Vector3(x, 0.18, z), Vector3(0.12, 0.36, 0.36), TYRE)
	_lamps(st, 0.3, 0.42, 1.24, -1.38)
	return st.commit()

## The shirt takes the instance colour; legs and head are dark or skin, tinted only slightly.
static func walker() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0.0, 0.26, 0.0), Vector3(0.18, 0.52, 0.13), LEGS)
	_box(st, Vector3(0.0, 0.72, 0.0), Vector3(0.24, 0.42, 0.15), WHITE)
	_box(st, Vector3(0.0, 1.03, 0.0), Vector3(0.14, 0.16, 0.14), SKIN)
	return st.commit()
