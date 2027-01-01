extends TestCase

func _grid() -> Grid:
	return Grid.new(48, 48)

func _verts(m: ArrayMesh) -> PackedVector3Array:
	return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]

func test_empty_chunk_has_no_mesh() -> void:
	assert_true(RoadView.build_chunk(_grid(), Vector2i(0, 0)) == null)

func test_mesh_stays_inside_its_chunk() -> void:
	var g := _grid()
	for x in range(10, 20):
		g.set_net(x, 5, Defs.Net.ROAD)
	var m := RoadView.build_chunk(g, Vector2i(0, 0))
	for v in _verts(m):
		assert_true(v.x >= 0.0 and v.x <= 16.0 * Defs.TILE_SIZE, "x %f" % v.x)

func test_arms_from_mask() -> void:
	assert_eq(RoadView.arms(RoadView.E | RoadView.N), [RoadView.E, RoadView.N] as Array[int])
	assert_eq(RoadView.arms(0), [] as Array[int])

func test_shapes_differ_by_connection() -> void:
	# Connected sides become asphalt, so each shape has a different geometry.
	var counts: Dictionary = {}
	var layouts: Dictionary = {
		"end": [Vector2i(6, 5)],
		"straight": [Vector2i(4, 5), Vector2i(6, 5)],
		"corner": [Vector2i(6, 5), Vector2i(5, 6)],
		"cross": [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)],
	}
	var g0 := _grid()
	g0.set_net(5, 5, Defs.Net.ROAD)
	assert_eq(g0.road_mask(5, 5), 0)
	for name: String in layouts:
		var g := _grid()
		g.set_net(5, 5, Defs.Net.ROAD)
		for p: Vector2i in layouts[name]:
			g.set_net(p.x, p.y, Defs.Net.ROAD)
		counts[name] = _center_asphalt_cells(g)
	assert_eq(counts["end"], 2)
	assert_eq(counts["straight"], 3)
	assert_eq(counts["corner"], 3)
	assert_eq(counts["cross"], 5)

## Asphalt cells really present in the built mesh for tile (5,5): up-facing quads at road height.
func _center_asphalt_cells(g: Grid) -> int:
	var arrays: Array = RoadView.build_chunk(g, Vector2i(0, 0)).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var n := 0
	for q in range(0, verts.size(), 6):  # road geometry is always 6-vertex quads
		var mid := Vector3.ZERO
		for k in 6:
			mid += verts[q + k] / 6.0
		if normals[q].y > 0.99 and is_equal_approx(mid.y, RoadView.ASPHALT_Y) \
				and mid.x > 20.0 and mid.x < 24.0 and mid.z > 20.0 and mid.z < 24.0:
			n += 1
	return n

func test_changed_chunks_ignores_unchanged_tiles() -> void:
	var g := _grid()
	var snap := g.net.duplicate()
	assert_eq(RoadView.changed_chunks(snap, g, g.rect()).size(), 0, "growth-style dirty rect")

func test_changed_chunks_updates_snapshot_once() -> void:
	var g := _grid()
	var snap := g.net.duplicate()
	g.set_net(5, 5, Defs.Net.ROAD)
	assert_eq(RoadView.changed_chunks(snap, g, Rect2i(5, 5, 1, 1)), [Vector2i(0, 0)] as Array[Vector2i])
	assert_eq(RoadView.changed_chunks(snap, g, Rect2i(5, 5, 1, 1)).size(), 0, "already recorded")

func test_edge_tile_dirties_neighbour_chunk() -> void:
	var g := _grid()
	var snap := g.net.duplicate()
	g.set_net(15, 5, Defs.Net.ROAD)
	var c := RoadView.changed_chunks(snap, g, Rect2i(15, 5, 1, 1))
	assert_true(c.has(Vector2i(0, 0)))
	assert_true(c.has(Vector2i(1, 0)), "next tile's road shape depends on this one")

func test_power_line_builds_geometry() -> void:
	var g := _grid()
	g.set_net(5, 5, Defs.Net.POWER_LINE)
	g.set_net(6, 5, Defs.Net.POWER_LINE)
	var m := RoadView.build_chunk(g, Vector2i(0, 0))
	assert_true(m.get_aabb().size.y > 5.0, "poles stand up")
