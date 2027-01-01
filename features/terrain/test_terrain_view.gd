extends TestCase

func _grid() -> Grid:
	var g := Grid.new(16, 16)
	for y in 16:
		for x in range(6, 13):
			g.set_terrain(x, y, Defs.Terrain.WATER)
	g.set_terrain(1, 1, Defs.Terrain.TREES)
	g.set_terrain(2, 1, Defs.Terrain.TREES)
	return g

func test_map_image_channels() -> void:
	var img := TerrainView.map_image(_grid())
	assert_eq(img.get_width(), 16)
	assert_true(img.get_pixel(9, 4).r > 0.99, "water mask")
	assert_true(img.get_pixel(1, 1).r < 0.01, "land mask")
	assert_true(img.get_pixel(9, 4).g > img.get_pixel(6, 4).g, "deeper mid-river")
	assert_eq(img.get_pixel(1, 1).g, 0.0, "land has no depth")

func test_shore_distance() -> void:
	var d := TerrainView.shore_distance(_grid())
	var g := _grid()
	assert_eq(d[g.idx(6, 3)], 1)
	assert_eq(d[g.idx(8, 3)], 3)
	assert_eq(d[g.idx(0, 3)], 0)
	var all_water := Grid.new(4, 4)
	all_water.terrain.fill(Defs.Terrain.WATER)
	assert_eq(TerrainView.shore_distance(all_water)[5], TerrainView.SHORE_DISTANCE_TILES, "no land anywhere")

func test_tree_instances_stable_and_on_their_tile() -> void:
	var g := _grid()
	var a := TerrainView.tree_instances(g, 7)
	var total := 0
	for v in TerrainView.TREE_VARIANTS:
		var xforms: Array = a[v]["xforms"]
		total += xforms.size()
		assert_eq(xforms.size(), (a[v]["colors"] as PackedColorArray).size())
		for t: Transform3D in xforms:
			assert_true(t.origin.z >= 4.0 and t.origin.z <= 8.0, "row 1")
			assert_true(t.origin.x >= 4.0 and t.origin.x <= 12.0, "columns 1-2")
	assert_true(total >= 4 and total <= 6, "2-3 per tile (%d)" % total)
	var b := TerrainView.tree_instances(g, 7)
	assert_eq(a[0]["xforms"], b[0]["xforms"], "deterministic")

func test_clearing_neighbour_leaves_tree_in_place() -> void:
	var g := _grid()
	var before := TerrainView.tree_instances(g, 7)
	g.set_terrain(1, 1, Defs.Terrain.GRASS)
	var after := TerrainView.tree_instances(g, 7)
	var old_points: Array = []
	for v in TerrainView.TREE_VARIANTS:
		old_points.append_array(before[v]["xforms"])
	for v in TerrainView.TREE_VARIANTS:
		for t: Transform3D in after[v]["xforms"]:
			assert_true(old_points.has(t), "survivor unchanged")

func test_trees_differ_only_inside_rect() -> void:
	var g := _grid()
	var snap := g.terrain.duplicate()
	assert_true(not TerrainView.trees_differ(snap, g, g.rect()), "same")
	g.set_terrain(1, 1, Defs.Terrain.GRASS)
	assert_true(TerrainView.trees_differ(snap, g, Rect2i(0, 0, 4, 4)))
	assert_true(not TerrainView.trees_differ(snap, g, Rect2i(5, 5, 4, 4)), "outside rect")
	assert_true(TerrainView.trees_differ(PackedByteArray(), g, Rect2i(5, 5, 1, 1)), "no snapshot yet")

func test_tree_meshes_have_geometry() -> void:
	for v in TerrainView.TREE_VARIANTS:
		var m := TerrainView.tree_mesh(v)
		assert_eq(m.get_surface_count(), 1)
		assert_true(m.get_aabb().size.y > 4.0, "variant %d tall enough" % v)

func test_usage_map_marks_built_tiles() -> void:
	var g := Grid.new(16, 16)
	g.set_net(3, 5, Defs.Net.ROAD)
	g.set_building(9, 9, 42)
	var img := TerrainView.usage_image(g)
	assert_true(img.get_pixel(3, 5).r > 0.9, "road")
	assert_true(img.get_pixel(9, 9).r > 0.9, "building")
	assert_true(img.get_pixel(0, 0).r < 0.1, "open ground")

func test_far_trees_are_simpler() -> void:
	for v in TerrainView.TREE_VARIANTS:
		var near: int = (TerrainView.tree_mesh(v).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var far: int = (TerrainView.tree_mesh(v, true).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		assert_true(far < near)
