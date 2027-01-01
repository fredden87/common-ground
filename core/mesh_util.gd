class_name MeshUtil
extends RefCounted
## Composes low-poly meshes from primitives with per-part vertex colours.

## Append surface 0 of `mesh`, transformed and tinted, to an open TRIANGLES SurfaceTool.
## A non-negative `uv` is written to every vertex; a tool that takes UVs must always get them.
static func add(st: SurfaceTool, mesh: PrimitiveMesh, xform: Transform3D, color: Color, uv: Vector2 = Vector2(-1.0, -1.0)) -> void:
	var arrays := mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var basis_n := xform.basis.inverse().transposed()
	for i in indices:
		st.set_color(color)
		if uv.x >= 0.0:
			st.set_uv(uv)
		st.set_normal((basis_n * normals[i]).normalized())
		st.add_vertex(xform * verts[i])

static func cone(radius: float, height: float, segments: int = 7) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	m.cap_top = false
	return m

static func cylinder(radius: float, height: float, segments: int = 6) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	return m

static func blob(radius: float, height: float, segments: int = 8, rings: int = 4) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = rings
	return m

## Material that shows vertex (and MultiMesh instance) colours.
static func vertex_color_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.9
	return mat
