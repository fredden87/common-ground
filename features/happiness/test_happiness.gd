extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(60, 30)
	Milestones.unlock_all(s)
	s.money = 1000000
	_ok(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 59, "by": 10})
	_ok(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 0, "y": 7})
	return s

func _ok(s: CityState, c: Dictionary) -> void:
	assert_eq(Commands.try_apply(s, c), "", str(c))

func _house(s: CityState, x: int, y: int, bt: int = Defs.BType.RES) -> Dictionary:
	var id := s.add_building(bt, Rect2i(x, y, 1, 1))
	Utilities.recompute(s)
	return s.buildings[id]

func _place(s: CityState, bt: int, x: int, y: int) -> void:
	_ok(s, {"type": Commands.PLACE_BUILDING, "btype": bt, "x": x, "y": y})

func test_police_coverage_raises_happiness() -> void:
	var s := _city()
	var near := _house(s, 22, 11)
	var far := _house(s, 50, 11)
	_place(s, Defs.BType.POLICE, 20, 8)
	Happiness.update(s)
	assert_true(s.coverage[s.grid.idx(22, 11)] & Defs.Cover.POLICE)
	assert_true(not (s.coverage[s.grid.idx(50, 11)] & Defs.Cover.POLICE))
	assert_eq(int(near["happiness"]) - int(far["happiness"]), Happiness.COVER_BONUS[Defs.Cover.POLICE])

func test_unpowered_service_gives_no_coverage_but_park_does() -> void:
	var s := CityState.new()
	s.grid = Grid.new(30, 30)
	Milestones.unlock_all(s)
	_ok(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 29, "by": 10})
	_place(s, Defs.BType.CLINIC, 5, 8)
	_place(s, Defs.BType.PARK, 15, 8)
	Happiness.update(s)
	assert_eq(s.coverage[s.grid.idx(6, 11)] & Defs.Cover.CLINIC, 0)
	assert_true(s.coverage[s.grid.idx(16, 11)] & Defs.Cover.PARK)

func test_industry_pollutes_neighbours() -> void:
	var s := _city()
	var clean := _house(s, 45, 11)
	var dirty := _house(s, 31, 11)
	var factory := s.add_building(Defs.BType.IND, Rect2i(30, 11, 1, 1), {"level": 3})
	Utilities.recompute(s)
	Happiness.update(s)
	assert_true(s.pollution[s.grid.idx(31, 11)] > 50)
	assert_eq(s.pollution[s.grid.idx(45, 11)], 0)
	assert_true(int(dirty["happiness"]) < int(clean["happiness"]))
	assert_true(s.buildings.has(factory))

func test_land_value_near_park_and_water() -> void:
	var s := _city()
	_place(s, Defs.BType.PARK, 40, 8)
	s.grid.set_terrain(55, 25, Defs.Terrain.WATER)
	Happiness.update(s)
	var base := s.land_value[s.grid.idx(25, 25)]
	assert_true(s.land_value[s.grid.idx(41, 11)] > base, "park")
	assert_true(s.land_value[s.grid.idx(54, 24)] > base, "waterfront")
	assert_true(s.land_value[s.grid.idx(2, 11)] < base, "next to the power plant")

func test_tax_and_missing_utilities_lower_happiness() -> void:
	var s := _city()
	var h := _house(s, 25, 11)
	var lonely := _house(s, 25, 25)  # unpowered
	Happiness.update(s)
	var at_default := int(h["happiness"])
	assert_eq(at_default - int(lonely["happiness"]), Defs.HAPPINESS_NO_POWER)
	s.tax_rate = Defs.DEFAULT_TAX_RATE + 5
	var changed := Happiness.update(s)
	assert_true(changed.has(int(h["id"])))
	assert_eq(int(h["happiness"]), at_default - 5 * Happiness.HAPPINESS_TAX_PER_POINT)
	assert_true(s.stats.has("happiness"))

func test_layers_rebuilt_after_load() -> void:
	var s := _city()
	_place(s, Defs.BType.PARK, 40, 8)
	Happiness.update(s)
	var r := CityState.from_dict(s.to_dict())
	assert_eq(r.coverage.size(), 0, "derived layers not serialised")
	Happiness.compute_layers(r)
	assert_eq(r.land_value, s.land_value)
