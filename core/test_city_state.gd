extends TestCase

func _sample() -> CityState:
	var s := CityState.create(77, 32, 32)
	s.money = 12345
	s.day = 95
	s.tax_rate = 11
	s.grid.set_net(4, 4, Defs.Net.ROAD)
	s.grid.set_zone(5, 4, Defs.Zone.R)
	s.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1), {"pop": 6})
	s.add_building(Defs.BType.POWER_PLANT, Rect2i(10, 10, 3, 3))
	s.stats = {"population": 6, "happiness": 0.75}
	s.history = {"money": [50000, 48000]}
	s.unlocked = ["police"]
	return s

func test_date_helpers() -> void:
	var s := CityState.new()
	s.day = 30 * 12 * 2 + 30 * 3 + 7
	assert_eq(s.year(), 2)
	assert_eq(s.month(), 3)
	assert_eq(s.day_of_month(), 7)

func test_add_remove_building_stamps_grid() -> void:
	var s := CityState.create(1, 32, 32)
	var id := s.add_building(Defs.BType.POWER_PLANT, Rect2i(2, 2, 3, 3))
	assert_eq(s.grid.get_building(4, 4), id)
	assert_eq(s.building_at(3, 3)["type"], Defs.BType.POWER_PLANT)
	assert_eq(s.next_id, id + 1)
	assert_eq(s.remove_building(id), Rect2i(2, 2, 3, 3))
	assert_eq(s.grid.get_building(4, 4), 0)
	assert_true(s.buildings.is_empty())

func test_roundtrip_equal() -> void:
	var s := _sample()
	var r := CityState.from_dict(s.to_dict())
	assert_eq(r.grid.checksum(), s.grid.checksum())
	assert_eq(r.buildings.size(), 2)
	assert_eq(r.money, 12345)
	assert_eq(r.rng_state, s.rng_state)
	assert_eq(r.checksum(), s.checksum())

func test_roundtrip_through_json_text() -> void:
	var s := _sample()
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var r := CityState.from_dict(parsed)
	assert_eq(r.checksum(), s.checksum(), "checksum after JSON")
	assert_eq(typeof(r.buildings[1]["pop"]), TYPE_INT)
	assert_eq(r.rng_state, s.rng_state, "64-bit rng state survives JSON")

func test_checksum_stable_and_sensitive() -> void:
	var s := _sample()
	var c := s.checksum()
	assert_eq(s.checksum(), c, "stable")
	assert_eq(_sample().checksum(), c, "same construction")
	s.money += 1
	assert_true(s.checksum() != c, "money")
	var t := _sample(); t.grid.set_net(0, 0, Defs.Net.POWER_LINE)
	assert_true(t.checksum() != c, "grid")
	var u := _sample(); u.buildings[1]["level"] = 2
	assert_true(u.checksum() != c, "building field")
	var v := _sample(); v.stats["population"] = 7
	assert_true(v.checksum() != c, "stats")

func test_checksum_ignores_dict_order() -> void:
	var a := _sample(); a.stats = {"a": 1, "b": 2}
	var b := _sample(); b.stats = {"b": 2, "a": 1}
	assert_eq(a.checksum(), b.checksum())
