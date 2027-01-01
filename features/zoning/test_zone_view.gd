extends TestCase

func _grid() -> Grid:
	return Grid.new(48, 48)

func _vertex_count(m: ArrayMesh) -> int:
	return (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()

func test_empty_chunk_has_no_mesh() -> void:
	assert_true(ZoneView.build_chunk(_grid(), Vector2i(0, 0)) == null)

func test_one_quad_per_empty_zoned_tile() -> void:
	var g := _grid()
	g.set_zone(1, 1, Defs.Zone.R)
	g.set_zone(2, 1, Defs.Zone.C)
	g.set_zone(3, 1, Defs.Zone.I)
	g.set_zone(4, 1, Defs.Zone.R)
	g.set_building(4, 1, 9)
	assert_eq(_vertex_count(ZoneView.build_chunk(g, Vector2i(0, 0))), 18, "3 tiles; the built one is skipped")

func test_each_zone_gets_its_own_colour() -> void:
	var g := _grid()
	g.set_zone(1, 1, Defs.Zone.C)
	var colors: PackedColorArray = ZoneView.build_chunk(g, Vector2i(0, 0)).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var want: Color = ZoneView.COLORS[Defs.Zone.C]
	# Vertex colours are stored as 8 bits per channel, so allow one step of rounding.
	assert_true(absf(colors[0].r - want.r) < 0.005 and absf(colors[0].g - want.g) < 0.005 \
			and absf(colors[0].b - want.b) < 0.005, str(colors[0]))

func test_only_real_changes_dirty_a_chunk() -> void:
	var g := _grid()
	var snap := ZoneView.overlay_layer(g)
	assert_eq(ZoneView.changed_chunks(snap, g, g.rect()).size(), 0)
	g.set_zone(20, 3, Defs.Zone.R)
	assert_eq(ZoneView.changed_chunks(snap, g, g.rect()), [Vector2i(1, 0)] as Array[Vector2i])
	assert_eq(ZoneView.changed_chunks(snap, g, g.rect()).size(), 0, "recorded")

func test_building_appearing_clears_the_tint() -> void:
	var g := _grid()
	g.set_zone(5, 5, Defs.Zone.R)
	var snap := ZoneView.overlay_layer(g)
	g.set_building(5, 5, 3)
	assert_eq(ZoneView.changed_chunks(snap, g, Rect2i(5, 5, 1, 1)).size(), 1)
	assert_eq(ZoneView.overlay_at(g, g.idx(5, 5)), Defs.Zone.NONE)
