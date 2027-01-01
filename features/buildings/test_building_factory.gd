extends TestCase

const GROWN: Array[int] = [Defs.BType.RES, Defs.BType.COM, Defs.BType.IND]
const PLACED: Array[int] = [Defs.BType.POWER_PLANT, Defs.BType.WATER_PUMP, Defs.BType.POLICE,
	Defs.BType.FIRE, Defs.BType.CLINIC, Defs.BType.SCHOOL, Defs.BType.PARK]

func _assert_in_footprint(m: ArrayMesh, bt: int, what: String) -> void:
	var fp := Defs.footprint(bt)
	var box := m.get_aabb()
	var hx: float = fp.x * Defs.TILE_SIZE * 0.5 + 0.01
	var hz: float = fp.y * Defs.TILE_SIZE * 0.5 + 0.01
	assert_true(box.position.x >= -hx and box.end.x <= hx and box.position.z >= -hz and box.end.z <= hz,
		"%s outside footprint: %s" % [what, str(box)])
	assert_true(box.position.y >= -0.01, "%s below ground" % what)

func test_every_grown_variant_fits_its_lot() -> void:
	for bt in GROWN:
		for level in range(1, Defs.MAX_LEVEL + 1):
			for v in BuildingFactory.VARIANTS:
				var m := BuildingFactory.mesh_for(bt, level, v)
				_assert_in_footprint(m, bt, "type %d L%d v%d" % [bt, level, v])
				assert_eq(m.get_surface_count(), 2, "body + glass")

func test_every_placed_building_fits_and_has_body() -> void:
	for bt in PLACED:
		var m := BuildingFactory.mesh_for(bt, 1, 0)
		_assert_in_footprint(m, bt, "placed %d" % bt)
		assert_true(m.get_aabb().size.y > 1.0, "placed %d has height" % bt)

func test_levels_get_taller() -> void:
	for bt in GROWN:
		for v in BuildingFactory.VARIANTS:
			var h1: float = BuildingFactory.mesh_for(bt, 1, v).get_aabb().end.y
			var h3: float = BuildingFactory.mesh_for(bt, 3, v).get_aabb().end.y
			assert_true(h3 > h1, "type %d v%d: %f vs %f" % [bt, v, h1, h3])

func test_cache_and_variant_wrap() -> void:
	assert_true(BuildingFactory.mesh_for(Defs.BType.RES, 1, 1) == BuildingFactory.mesh_for(Defs.BType.RES, 1, 1 + BuildingFactory.VARIANTS))

func test_variants_differ() -> void:
	var sizes: Dictionary = {}
	for v in BuildingFactory.VARIANTS:
		sizes[BuildingFactory.mesh_for(Defs.BType.RES, 1, v).get_aabb().size] = true
	assert_true(sizes.size() > 1, "houses vary")

func test_glass_shares_one_material() -> void:
	var a := BuildingFactory.mesh_for(Defs.BType.RES, 2, 0)
	var b := BuildingFactory.mesh_for(Defs.BType.COM, 3, 1)
	assert_true(a.surface_get_material(1) == b.surface_get_material(1), "night lighting flips one material")

## Every triangle must be clockwise seen from where its normal points, or it is culled.
func _assert_faces_outward(m: ArrayMesh, surface: int, what: String) -> void:
	var a: Array = m.surface_get_arrays(surface)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count: int = indices.size() if not indices.is_empty() else verts.size()
	var at := func(k: int) -> int: return indices[k] if not indices.is_empty() else k
	var bad := 0
	for t in range(0, count, 3):
		var p0: Vector3 = verts[at.call(t)]
		var cross: Vector3 = (verts[at.call(t + 1)] - p0).cross(verts[at.call(t + 2)] - p0)
		if cross.dot(normals[at.call(t)]) > 0.0001:
			bad += 1
	assert_eq(bad, 0, "%s back-facing triangles" % what)

func test_windows_and_roofs_face_outward() -> void:
	_assert_faces_outward(BuildingFactory.mesh_for(Defs.BType.RES, 1, 0), 1, "house glass")
	_assert_faces_outward(BuildingFactory.mesh_for(Defs.BType.RES, 1, 0), 0, "house body")
	_assert_faces_outward(BuildingFactory.mesh_for(Defs.BType.COM, 3, 2), 1, "tower glass")

func test_windows_on_all_four_walls() -> void:
	var a: Array = BuildingFactory.mesh_for(Defs.BType.RES, 1, 0).surface_get_arrays(1)
	var seen: Dictionary = {}
	for n: Vector3 in a[Mesh.ARRAY_NORMAL]:
		seen[Vector3i(n.round())] = true
	assert_eq(seen.size(), 4, str(seen.keys()))

func test_far_meshes_are_lighter_but_same_size() -> void:
	for level in [1, 3]:
		var near := BuildingFactory.mesh_for(Defs.BType.COM, level, 0)
		var far := BuildingFactory.mesh_for(Defs.BType.COM, level, 0, true)
		assert_true(far.get_surface_count() == 2, "still has windows for night")
		var near_verts: int = (near.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var far_verts: int = (far.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		assert_true(far_verts < near_verts)
		assert_true(absf(near.get_aabb().size.y - far.get_aabb().size.y) < 0.8, "same silhouette")

func test_body_faces_outward_on_chamfered_walls() -> void:
	var m := BuildingFactory.mesh_for(Defs.BType.COM, 2, 1)
	var a: Array = m.surface_get_arrays(0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices: Variant = a[Mesh.ARRAY_INDEX]
	if indices == null:
		for t in range(0, verts.size(), 3):
			assert_true((verts[t + 1] - verts[t]).cross(verts[t + 2] - verts[t]).dot(normals[t]) <= 0.0001)

func test_new_house_plans_build() -> void:
	for v in [4, 5]:
		for level in [1, 2]:
			assert_true(BuildingFactory.mesh_for(Defs.BType.RES, level, v).get_aabb().size.y > 2.0)
