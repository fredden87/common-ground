extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(30, 30)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 29, "by": 10})
	return s

func _police() -> Dictionary:
	return {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POLICE, "x": 5, "y": 8}

func test_locked_until_population() -> void:
	var s := _city()
	assert_eq(Commands.validate(s, _police()), "Locked: reach 100 population")
	assert_eq(Commands.validate(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 5, "y": 7}), "", "plants always open")
	s.stats["population"] = 99
	assert_eq(Milestones.update(s), [] as Array[String])
	s.stats["population"] = 100
	assert_eq(Milestones.update(s), ["Village"] as Array[String])
	assert_eq(Commands.validate(s, _police()), "")
	assert_true(not Milestones.is_unlocked(s, Defs.BType.SCHOOL))
	assert_eq(Milestones.required_pop(Defs.BType.SCHOOL), 500)

func test_multiple_milestones_at_once_and_permanent() -> void:
	var s := _city()
	s.stats["population"] = 2500
	assert_eq(Milestones.update(s), ["Village", "Town", "City"] as Array[String])
	assert_eq(Milestones.level(s), 2)
	assert_true(Milestones.is_unlocked(s, Defs.BType.FIRE))
	s.stats["population"] = 10
	assert_eq(Milestones.update(s), [] as Array[String])
	assert_true(Milestones.is_unlocked(s, Defs.BType.FIRE), "unlocks are permanent")

func test_unlocks_survive_serialisation_and_tick_reports() -> void:
	var s := _city()
	s.add_building(Defs.BType.RES, Rect2i(3, 11, 1, 1), {"pop": 150})
	var d := Simulation.tick(s)
	assert_eq(d["milestones"], ["Village"] as Array[String])
	assert_true((d["unlocked"] as Array).has("police"))
	var r := CityState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_true(Milestones.is_unlocked(r, Defs.BType.POLICE))
	assert_eq(Milestones.level(r), 0)
