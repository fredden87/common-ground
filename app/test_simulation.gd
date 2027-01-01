extends TestCase

## 40×40 flat map: road along row 20, a 10-wide strip zoned R either side, plant + optional pump.
func _city(with_power: bool = true, with_water: bool = false, seed_v: int = 3) -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(40, 40)
	s.rng_state = Rng.new(seed_v).get_state()
	s.money = 1000000
	_ok(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 20, "bx": 39, "by": 20})
	_ok(s, {"type": Commands.ZONE_RECT, "x": 10, "y": 17, "w": 20, "h": 3, "zone": Defs.Zone.R})
	_ok(s, {"type": Commands.ZONE_RECT, "x": 10, "y": 21, "w": 10, "h": 3, "zone": Defs.Zone.C})
	_ok(s, {"type": Commands.ZONE_RECT, "x": 20, "y": 21, "w": 10, "h": 3, "zone": Defs.Zone.I})
	if with_power:
		_ok(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 1, "y": 17})
	if with_water:
		for x in 40:
			s.grid.set_terrain(x, 39, Defs.Terrain.WATER)
		_ok(s, {"type": Commands.ROAD_LINE, "ax": 35, "ay": 20, "bx": 35, "by": 37})
		_ok(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.WATER_PUMP, "x": 36, "y": 37})
	return s

func _ok(s: CityState, c: Dictionary) -> void:
	assert_eq(Commands.try_apply(s, c), "", str(c))

func _run(s: CityState, n: int) -> void:
	for i in n:
		Simulation.tick(s)

func _count(s: CityState, bt: int) -> int:
	var n := 0
	for b in s.buildings.values():
		if int(b["type"]) == bt:
			n += 1
	return n

func test_grows_with_road_zone_power() -> void:
	var s := _city()
	_run(s, 60)
	assert_true(_count(s, Defs.BType.RES) >= 10, "houses grew (%d)" % _count(s, Defs.BType.RES))
	assert_true(_count(s, Defs.BType.COM) + _count(s, Defs.BType.IND) > 0, "C/I grew")
	assert_true(int(s.stats["population"]) > 0)
	assert_eq(s.day, 60)
	for b in s.buildings.values():
		if Defs.is_grown(int(b["type"])):
			assert_true(s.grid.get_zone(b["x"], b["y"]) != Defs.Zone.NONE, "grows on zoned tile")

func test_no_power_no_growth() -> void:
	var s := _city(false)
	_run(s, 60)
	assert_eq(s.buildings.size(), 0)

func test_deterministic_same_seed() -> void:
	var a := _city(true, true, 11)
	var b := _city(true, true, 11)
	_run(a, 120)
	_run(b, 120)
	assert_eq(a.checksum(), b.checksum())
	var c := _city(true, true, 12)
	_run(c, 120)
	assert_true(c.checksum() != a.checksum(), "different seed differs")

func test_level_up_needs_water() -> void:
	var dry := _city(true, false)
	_run(dry, 200)
	for b in dry.buildings.values():
		if Defs.is_grown(int(b["type"])):
			assert_eq(int(b["level"]), 1, "no water → stays level 1")
	var wet := _city(true, true)
	_run(wet, 200)
	var max_level := 1
	for b in wet.buildings.values():
		if Defs.is_grown(int(b["type"])):
			max_level = maxi(max_level, int(b["level"]))
	assert_true(max_level >= 2, "watered buildings level up")

func test_abandon_then_collapse_when_power_lost() -> void:
	var s := _city()
	_run(s, 40)
	var n := s.buildings.size() - 1  # minus the plant
	assert_true(n > 0)
	var plant_id := 0
	for id in s.buildings:
		if int(s.buildings[id]["type"]) == Defs.BType.POWER_PLANT:
			plant_id = id
	_ok(s, {"type": Commands.BULLDOZE_RECT, "x": 1, "y": 17, "w": 3, "h": 3})
	assert_true(not s.buildings.has(plant_id))
	_run(s, Growth.DISTRESS_DAYS_TO_ABANDON)
	var abandoned := 0
	for b in s.buildings.values():
		abandoned += int(b["abandoned"])
		assert_eq(int(b["pop"]) + int(b["jobs"]), 0, "abandoned buildings empty")
	assert_eq(abandoned, s.buildings.size(), "all abandoned")
	assert_eq(int(s.stats["population"]), 0)
	_run(s, Growth.ABANDONED_DAYS_TO_COLLAPSE)
	assert_eq(s.buildings.size(), 0, "collapsed")
	assert_true(s.grid.get_zone(12, 18) == Defs.Zone.R, "zone survives collapse")

func test_delta_shape() -> void:
	var s := _city()
	var saw_added := false
	for i in 30:
		var d := Simulation.tick(s)
		assert_eq(d["day"], s.day)
		if not (d["added"] as Array).is_empty():
			saw_added = true
			assert_eq((d["dirty"] as Array).size(), 4)
			var b: Dictionary = d["added"][0]
			assert_true(s.buildings.has(b["id"]))
	assert_true(saw_added)
