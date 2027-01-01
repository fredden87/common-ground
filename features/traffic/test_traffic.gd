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
