extends TestCase

func _roads(cells: Array[Vector2i]) -> Grid:
	var g := Grid.new(16, 16)
	g.terrain.fill(Defs.Terrain.GRASS)
	for c in cells:
		g.set_net(c.x, c.y, Defs.Net.ROAD)
	return g

func _line() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(2, 12):
		out.append(Vector2i(x, 5))
	return out

func _model() -> TrafficModel:
	return TrafficModel.new(0.7, 7.0, 0.06, 11)

func test_pose_keeps_right_of_the_centre_line() -> void:
	var east: Transform3D = TrafficModel.pose(Vector2i(3, 5), 0, 0, 0.5, 0.7, 0.06)
	assert_true(is_equal_approx(east.origin.z, 5.5 * 4.0 + 0.7), "heading +X, right is +Z")
	var west: Transform3D = TrafficModel.pose(Vector2i(3, 5), 2, 2, 0.5, 0.7, 0.06)
	assert_true(is_equal_approx(west.origin.z, 5.5 * 4.0 - 0.7), "opposing lane")

func test_pose_faces_travel() -> void:
	var east: Transform3D = TrafficModel.pose(Vector2i(3, 5), 0, 0, 0.5, 0.7, 0.06)
	assert_true((east.basis * Vector3(0, 0, 1)).is_equal_approx(Vector3(1, 0, 0)))

func test_tiles_join_without_a_jump_through_a_turn() -> void:
	var a: Transform3D = TrafficModel.pose(Vector2i(3, 5), 0, 1, 1.0, 0.7, 0.06)
	var b: Transform3D = TrafficModel.pose(Vector2i(3, 6), 1, 1, 0.0, 0.7, 0.06)
	assert_true(a.origin.is_equal_approx(b.origin))

func test_agents_stay_on_road() -> void:
	var g := _roads(_line())
	var m := _model()
	m.sync(g, 12)
	assert_eq(m.agents.size(), 12)
	for i in 400:
		m.step(0.1)
		for a in m.agents:
			assert_true(g.is_road(a.tile.x, a.tile.y))

func test_bulldozed_roads_drop_their_agents() -> void:
	var g := _roads(_line())
	var m := _model()
	m.sync(g, 10)
	g.net.fill(Defs.Net.NONE)
	m.sync(g, 10)
	assert_eq(m.agents.size(), 0, "nowhere left to spawn")
	m.step(0.5)

func test_target_shrinks_population() -> void:
	var m := _model()
	var g := _roads(_line())
	m.sync(g, 10)
	m.sync(g, 3)
	assert_eq(m.agents.size(), 3)

func test_lone_tile_never_spawns() -> void:
	var m := _model()
	m.sync(_roads([Vector2i(4, 4)] as Array[Vector2i]), 5)
	assert_eq(m.agents.size(), 0)

func test_traffic_scales_with_city_and_caps() -> void:
	assert_eq(TrafficView.car_target(0, 5000), 0)
	assert_eq(TrafficView.car_target(100, 0), 2, "a couple of early cars")
	assert_eq(TrafficView.car_target(100000, 1000000), TrafficView.MAX_CARS)
	assert_eq(TrafficView.walker_target(100000, 1000000), TrafficView.MAX_WALKERS)
	assert_eq(TrafficView.walker_target(10, 0), 0)

func test_lamps_sit_on_straights_at_intervals() -> void:
	var g := _roads(_line())
	var spots := StreetLights.lamp_spots(g)
	assert_true(spots.size() >= 2)
	for t in spots:
		var tile := Vector2i(int(t.origin.x / 4.0), int(t.origin.z / 4.0))
		assert_true(g.is_road(tile.x, tile.y), "post is inside the road tile's sidewalk")
		assert_eq(tile.y, 5)
		var arm_tip: Vector3 = t * Vector3(StreetLights.ARM_LENGTH, 0.0, 0.0)
		var centre_z: float = 5.5 * 4.0
		assert_true(absf(arm_tip.z - centre_z) < absf(t.origin.z - centre_z), "arm reaches over the road")

func test_no_lamp_on_a_junction() -> void:
	var cells := _line()
	for y in range(3, 8):
		cells.append(Vector2i(6, y))
	var g := _roads(cells)
	for t in StreetLights.lamp_spots(g):
		var tile := Vector2i(int(t.origin.x / 4.0), int(t.origin.z / 4.0))
		assert_true(tile != Vector2i(6, 5))

func test_chimneys_only_on_smoky_buildings() -> void:
	assert_eq(AmbientView.chimney_tops(Defs.BType.RES, 3).size(), 0)
	assert_eq(AmbientView.chimney_tops(Defs.BType.IND, 1).size(), 0)
	assert_eq(AmbientView.chimney_tops(Defs.BType.IND, 3).size(), 2)
	assert_eq(AmbientView.chimney_tops(Defs.BType.POWER_PLANT, 1).size(), 3)

func test_chimney_tops_are_at_the_top_of_the_mesh() -> void:
	for level in [2, 3]:
		var aabb: AABB = BuildingFactory.mesh_for(Defs.BType.IND, level, 0).get_aabb()
		var tallest: float = 0.0
		for top: Vector3 in AmbientView.chimney_tops(Defs.BType.IND, level):
			tallest = maxf(tallest, top.y)
		assert_true(absf(tallest - aabb.end.y) < 0.6, "level %d smoke at %f, mesh top %f" % [level, tallest, aabb.end.y])

func test_abandoned_factories_stop_smoking() -> void:
	var s := CityState.new()
	s.buildings[1] = {"id": 1, "type": Defs.BType.IND, "level": 3, "x": 1, "y": 1, "w": 1, "h": 1, "abandoned": 0, "seed": 0}
	assert_eq(AmbientView.smoke_sources(s).size(), 2)
	s.buildings[1]["abandoned"] = 1
	assert_eq(AmbientView.smoke_sources(s).size(), 0)

func test_rise_scale_ends_at_full_size() -> void:
	assert_true(BuildingView.rise_scale(0.0).y < 0.1)
	assert_true(BuildingView.rise_scale(1.0).is_equal_approx(Vector3.ONE))

func test_weathering_is_stable_and_abandoned_is_worst() -> void:
	var b := {"id": 5, "seed": 77}
	assert_eq(BuildingView.instance_custom(b, false), BuildingView.instance_custom(b, false))
	assert_eq(BuildingView.instance_custom(b, true).g, 1.0)
	assert_true(BuildingView.instance_custom(b, false).g <= 0.7)

func test_buckets_find_slots() -> void:
	var b := InstanceBuckets.new()
	b.add(1, "k")
	b.add(2, "k")
	assert_eq(b.slot_of(2), 1)
	b.remove(1)
	assert_eq(b.slot_of(2), 0, "swapped into the hole")
	assert_eq(b.slot_of(99), -1)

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

func test_usage_map_marks_built_tiles() -> void:
	var g := _roads(_line())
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

func test_resync_never_moves_an_agent_on_unchanged_roads() -> void:
	var cells := _line()
	for y in range(3, 8):
		cells.append(Vector2i(6, y))
	var g := _roads(cells)
	var m := _model()
	m.sync(g, 40)
	var before: Array[Transform3D] = []
	for a in m.agents:
		before.append(m.pose_of(a))
	for round_i in 8:
		m.sync(g, 40)
	for i in m.agents.size():
		assert_true(m.pose_of(m.agents[i]).is_equal_approx(before[i]), "agent %d stayed put" % i)

func test_resync_replans_when_the_exit_is_bulldozed() -> void:
	var g := _roads(_line())
	var m := _model()
	m.sync(g, 1)
	var a: TrafficModel.Agent = m.agents[0]
	a.tile = Vector2i(5, 5)
	a.in_dir = 0
	a.out_dir = 0
	g.set_net(6, 5, Defs.Net.NONE)
	m.sync(g, 1)
	assert_eq(a.out_dir, 2, "only the way back is left")
