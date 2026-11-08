extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(20, 20)
	Milestones.unlock_all(s)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 19, "by": 10})
	for x in range(0, 20):
		s.grid.set_terrain(x, 19, Defs.Terrain.WATER)
	return s

func _place(bt: int, x: int, y: int) -> Dictionary:
	return {"type": Commands.PLACE_BUILDING, "player_id": 2, "btype": bt, "x": x, "y": y}

func test_place_power_plant() -> void:
	var s := _city()
	var m := s.money
	assert_eq(Commands.try_apply(s, _place(Defs.BType.POWER_PLANT, 2, 7)), "")
	assert_eq(s.money, m - Defs.BUILDING_COST[Defs.BType.POWER_PLANT])
	var b := s.building_at(4, 9)
	assert_eq(b["type"], Defs.BType.POWER_PLANT)
	assert_eq(b["w"], 3)
	assert_eq(b["owner"], 2)

func test_footprint_overlap_rejected() -> void:
	var s := _city()
	Commands.apply(s, _place(Defs.BType.POWER_PLANT, 2, 7))
	assert_eq(Commands.validate(s, _place(Defs.BType.POLICE, 4, 8)), "Overlaps a building")
	assert_eq(Commands.validate(s, _place(Defs.BType.POLICE, 5, 9)), "Overlaps a road or power line")
	assert_eq(Commands.validate(s, _place(Defs.BType.POLICE, 5, 8)), "", "adjacent is fine")
	assert_eq(Commands.validate(s, _place(Defs.BType.POWER_PLANT, 18, 7)), "Out of bounds")

func test_must_touch_road() -> void:
	var s := _city()
	assert_eq(Commands.validate(s, _place(Defs.BType.CLINIC, 2, 2)), "Must be next to a road")
	assert_eq(Commands.validate(s, _place(Defs.BType.CLINIC, 2, 11)), "")

func test_pump_needs_water() -> void:
	var s := _city()
	assert_eq(Commands.validate(s, _place(Defs.BType.WATER_PUMP, 2, 11)), "Water pump must be next to water")
	# rows 11..18 dry, 19 water. Need road too: add a road down column 1.
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 1, "ay": 10, "bx": 1, "by": 18})
	assert_eq(Commands.validate(s, _place(Defs.BType.WATER_PUMP, 2, 17)), "")
	assert_eq(Commands.validate(s, _place(Defs.BType.WATER_PUMP, 2, 18)), "Can't build on water")

func test_invalid_type_and_funds() -> void:
	var s := _city()
	assert_eq(Commands.validate(s, _place(Defs.BType.RES, 2, 9)), "Can't place that")
	s.money = 100
	assert_true(Commands.validate(s, _place(Defs.BType.SCHOOL, 2, 8)).begins_with("Not enough money"))

func test_clears_trees_and_zones() -> void:
	var s := _city()
	s.grid.set_terrain(3, 8, Defs.Terrain.TREES)
	s.grid.set_zone(2, 9, Defs.Zone.R)
	var m := s.money
	Commands.apply(s, _place(Defs.BType.PARK, 2, 8))
	assert_eq(s.money, m - Defs.BUILDING_COST[Defs.BType.PARK] - Defs.COST_TREE_CLEAR)
	assert_eq(s.grid.get_terrain(3, 8), Defs.Terrain.GRASS)
	assert_eq(s.grid.get_zone(2, 9), Defs.Zone.NONE)
