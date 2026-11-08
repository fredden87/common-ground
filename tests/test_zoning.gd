extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(20, 20)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 19, "by": 10})
	return s

func _zone(x: int, y: int, w: int, h: int, z: int) -> Dictionary:
	return {"type": Commands.ZONE_RECT, "player_id": 1, "x": x, "y": y, "w": w, "h": h, "zone": z}

func _dezone(x: int, y: int, w: int, h: int) -> Dictionary:
	return {"type": Commands.DEZONE_RECT, "player_id": 1, "x": x, "y": y, "w": w, "h": h}

func test_zone_respects_road_distance() -> void:
	var s := _city()
	var m := s.money
	# rows 4..16 requested; only rows 7..9 and 11..13 are within 3 of the road at row 10
	assert_eq(Commands.try_apply(s, _zone(2, 4, 2, 13, Defs.Zone.R)), "")
	assert_eq(s.grid.get_zone(2, 7), Defs.Zone.R)
	assert_eq(s.grid.get_zone(2, 13), Defs.Zone.R)
	assert_eq(s.grid.get_zone(2, 6), Defs.Zone.NONE, "4 away")
	assert_eq(s.grid.get_zone(2, 14), Defs.Zone.NONE)
	assert_eq(s.grid.get_zone(2, 10), Defs.Zone.NONE, "road tile not zoned")
	assert_eq(s.money, m - 12 * Defs.COST_ZONE)

func test_zone_far_from_road_rejected() -> void:
	var s := _city()
	assert_true(Commands.validate(s, _zone(0, 0, 5, 5, Defs.Zone.C)).begins_with("Nothing to zone"))

func test_zone_skips_occupied_and_same_zone() -> void:
	var s := _city()
	s.grid.set_terrain(5, 9, Defs.Terrain.WATER)
	s.add_building(Defs.BType.POLICE, Rect2i(6, 8, 2, 2))
	s.grid.set_terrain(8, 9, Defs.Terrain.TREES)
	Commands.apply(s, _zone(4, 9, 5, 1, Defs.Zone.I))
	assert_eq(s.grid.get_zone(4, 9), Defs.Zone.I)
	assert_eq(s.grid.get_zone(5, 9), Defs.Zone.NONE, "water")
	assert_eq(s.grid.get_zone(6, 9), Defs.Zone.NONE, "building")
	assert_eq(s.grid.get_zone(8, 9), Defs.Zone.I, "trees can be zoned")
	assert_eq(Commands.cost(s, _zone(4, 9, 5, 1, Defs.Zone.I)), 0, "already zoned")
	assert_eq(Commands.cost(s, _zone(4, 9, 5, 1, Defs.Zone.R)), 2 * Defs.COST_ZONE, "rezone charges")

func test_zone_invalid_type_and_funds() -> void:
	var s := _city()
	assert_eq(Commands.validate(s, _zone(0, 9, 3, 1, 7)), "Invalid zone type")
	s.money = 10
	assert_true(Commands.validate(s, _zone(0, 9, 3, 1, Defs.Zone.R)).begins_with("Not enough money"))

func test_dezone_clears_zones_and_grown_buildings_for_free() -> void:
	var s := _city()
	Commands.apply(s, _zone(0, 8, 6, 2, Defs.Zone.R))
	var house := s.add_building(Defs.BType.RES, Rect2i(1, 9, 1, 1))
	var police := s.add_building(Defs.BType.POLICE, Rect2i(10, 8, 2, 2))
	var m := s.money
	assert_eq(Commands.try_apply(s, _dezone(0, 8, 12, 2)), "")
	assert_eq(s.money, m)
	assert_eq(s.grid.get_zone(3, 8), Defs.Zone.NONE)
	assert_true(not s.buildings.has(house), "grown building removed")
	assert_true(s.buildings.has(police), "service building kept")
	assert_eq(Commands.validate(s, _dezone(0, 8, 12, 2)), "Nothing to dezone")
