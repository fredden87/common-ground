extends TestCase
## Layout helper: 30×30 flat map, road along row 10 from x=0..29.

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(30, 30)
	s.money = 1000000
	_cmd(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 29, "by": 10})
	return s

func _cmd(s: CityState, c: Dictionary) -> void:
	var err := Commands.try_apply(s, c)
	assert_eq(err, "", "cmd %s" % str(c))

func _place(s: CityState, bt: int, x: int, y: int) -> void:
	_cmd(s, {"type": Commands.PLACE_BUILDING, "btype": bt, "x": x, "y": y})

func _house(s: CityState, x: int, y: int, level: int = 1) -> int:
	var id := s.add_building(Defs.BType.RES, Rect2i(x, y, 1, 1), {"level": level})
	Utilities.recompute(s)
	return id

func test_connected_building_powered_disconnected_not() -> void:
	var s := _city()
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	_house(s, 20, 11)   # touches the road
	_house(s, 20, 20)   # isolated
	assert_true(s.grid.is_powered(20, 11))
	assert_true(not s.grid.is_powered(20, 20))
	assert_true(s.grid.is_powered(15, 10), "road tile is live")
	assert_eq(s.stats["power_capacity"], Defs.POWER_PLANT_CAPACITY)
	assert_eq(s.stats["power_used"], Defs.POWER_USE_GROWN[Defs.BType.RES])

func test_power_line_connects() -> void:
	var s := _city()
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	var far := _house(s, 20, 20)
	_cmd(s, {"type": Commands.POWER_LINE, "ax": 20, "ay": 11, "bx": 20, "by": 19})
	assert_true(s.grid.is_powered(20, 20))
	assert_eq(s.grid.get_net(20, 15), Defs.Net.POWER_LINE)
	assert_eq(Commands.validate(s, {"type": Commands.POWER_LINE, "ax": 5, "ay": 10, "bx": 8, "by": 10}), "Already connected")
	# buildings conduct: a house adjacent to a powered house is powered
	_house(s, 21, 20)
	assert_true(s.grid.is_powered(21, 20))
	assert_true(s.buildings.has(far))

func test_no_plant_no_power() -> void:
	var s := _city()
	_house(s, 5, 11)
	assert_true(not s.grid.is_powered(5, 11))
	assert_eq(s.stats["power_capacity"], 0)

func test_over_capacity_deterministic_oldest_first() -> void:
	var s := _city()
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	# level-3 houses use 9 each; 400 / 9 = 44 powered
	var ids: Array[int] = []
	for i in 60:
		ids.append(s.add_building(Defs.BType.RES, Rect2i(3 + (i % 26), 11 + i / 26, 1, 1), {"level": 3}))
	Utilities.recompute(s)
	var powered := 0
	for id in ids:
		var b: Dictionary = s.buildings[id]
		if s.grid.is_powered(b["x"], b["y"]):
			powered += 1
	assert_eq(powered, 44)
	var first: Dictionary = s.buildings[ids[0]]
	var last: Dictionary = s.buildings[ids[59]]
	assert_true(s.grid.is_powered(first["x"], first["y"]), "oldest powered")
	assert_true(not s.grid.is_powered(last["x"], last["y"]), "newest dropped")
	var c := s.grid.checksum()
	Utilities.recompute(s)
	assert_eq(s.grid.checksum(), c, "recompute is idempotent")

func test_two_plants_add_capacity() -> void:
	var s := _city()
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	_place(s, Defs.BType.POWER_PLANT, 10, 7)
	assert_eq(s.stats["power_capacity"], 2 * Defs.POWER_PLANT_CAPACITY)

func test_water_needs_powered_pump_and_flows_through_roads() -> void:
	var s := _city()
	for x in 30:
		s.grid.set_terrain(x, 13, Defs.Terrain.WATER)
	_place(s, Defs.BType.WATER_PUMP, 25, 11)
	var h := _house(s, 5, 11)
	assert_true(not s.grid.is_watered(5, 11), "unpowered pump gives no water")
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	assert_true(s.grid.is_powered(25, 11), "pump powered via road")
	assert_true(s.grid.is_watered(5, 11), "house gets water via road pipes")
	assert_true(s.grid.is_watered(12, 10), "road tile carries water")
	assert_eq(s.stats["water_capacity"], Utilities.WATER_PUMP_CAPACITY)
	assert_eq(s.stats["water_used"], Utilities.WATER_USE_GROWN[Defs.BType.RES])
	# a house not touching a road gets no water even if powered via neighbour
	var h2 := _house(s, 5, 12)
	assert_true(s.grid.is_powered(5, 12))
	assert_true(not s.grid.is_watered(5, 12))
	assert_true(s.buildings.has(h) and s.buildings.has(h2))

func test_bulldozing_road_cuts_power() -> void:
	var s := _city()
	_place(s, Defs.BType.POWER_PLANT, 0, 7)
	_house(s, 20, 11)
	_cmd(s, {"type": Commands.BULLDOZE_RECT, "x": 10, "y": 10, "w": 1, "h": 1})
	assert_true(not s.grid.is_powered(20, 11))
