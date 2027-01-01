extends TestCase
## A mirror that only receives commands + deltas must stay identical to the host.

func _random_cmd(r: Rng, size: int) -> Dictionary:
	var x := r.range_i(0, size - 1)
	var y := r.range_i(0, size - 1)
	var bx := clampi(x + r.range_i(-12, 12), 0, size - 1)
	var by := clampi(y + r.range_i(-12, 12), 0, size - 1)
	var w := r.range_i(1, 8)
	var h := r.range_i(1, 8)
	match r.range_i(0, 9):
		0, 1, 2:
			return {"type": Commands.ROAD_LINE, "ax": x, "ay": y, "bx": bx, "by": by}
		3, 4, 5:
			return {"type": Commands.ZONE_RECT, "x": x, "y": y, "w": w, "h": h, "zone": r.range_i(1, 3)}
		6:
			return {"type": Commands.PLACE_BUILDING, "btype": r.pick([10, 11, 20, 21, 22, 23, 24]), "x": x, "y": y}
		7:
			return {"type": Commands.POWER_LINE, "ax": x, "ay": y, "bx": bx, "by": by}
		8:
			return {"type": Commands.BULLDOZE_RECT, "x": x, "y": y, "w": w, "h": h}
	return {"type": Commands.DEZONE_RECT, "x": x, "y": y, "w": w, "h": h}

func _seeded_town(host: CityState) -> void:
	# A guaranteed-valid starter town on cleared land so growth is exercised.
	for y in range(20, 36):
		for x in range(20, 50):
			host.grid.set_terrain(x, y, Defs.Terrain.GRASS)
	Commands.apply(host, {"type": Commands.ROAD_LINE, "ax": 20, "ay": 28, "bx": 49, "by": 28})
	Commands.apply(host, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 20, "y": 25})
	Commands.apply(host, {"type": Commands.ZONE_RECT, "x": 24, "y": 25, "w": 10, "h": 3, "zone": Defs.Zone.R})
	Commands.apply(host, {"type": Commands.ZONE_RECT, "x": 34, "y": 25, "w": 8, "h": 3, "zone": Defs.Zone.C})
	Commands.apply(host, {"type": Commands.ZONE_RECT, "x": 24, "y": 29, "w": 18, "h": 3, "zone": Defs.Zone.I})

func test_mirror_matches_host_over_200_ticks() -> void:
	var host := MapGen.new_city(2024, 64, 64)
	host.money = 5000000
	_seeded_town(host)
	var mirror := CityState.from_dict(host.to_dict())
	assert_eq(mirror.checksum(), host.checksum(), "initial snapshot")
	var r := Rng.new(99)
	var applied := 0
	var saw_removed := false
	var max_buildings := 0
	for t in 200:
		for c in r.range_i(0, 2):
			var cmd := _random_cmd(r, 64)
			if Commands.validate(host, cmd) == "":
				Commands.apply(host, cmd)
				Commands.apply(mirror, cmd.duplicate())
				applied += 1
		var delta := Simulation.tick(host)
		saw_removed = saw_removed or not (delta["removed"] as Array).is_empty()
		Simulation.apply_delta(mirror, delta)
		max_buildings = maxi(max_buildings, host.buildings.size())
		if t % 5 == 0 or t == 199:
			assert_eq(mirror.checksum(), host.checksum(), "tick %d" % t)
	assert_eq(mirror.grid.checksum(), host.grid.checksum(), "grid incl. power/water")
	assert_true(applied > 50, "commands applied (%d)" % applied)
	assert_true(max_buildings > 30, "city grew (%d)" % max_buildings)

func test_collapse_and_regrow_in_delta() -> void:
	var host := CityState.new()
	host.grid = Grid.new(16, 16)
	var id := host.add_building(Defs.BType.RES, Rect2i(3, 3, 1, 1), {"abandoned": 1, "abandoned_days": Growth.ABANDONED_DAYS_TO_COLLAPSE - 1})
	var mirror := CityState.from_dict(host.to_dict())
	var d := Simulation.tick(host)
	assert_eq(d["removed"], [id])
	Simulation.apply_delta(mirror, d)
	assert_eq(mirror.grid.get_building(3, 3), 0)
	assert_eq(mirror.checksum(), host.checksum())

func test_delta_does_not_alias_host() -> void:
	var host := MapGen.new_city(5, 32, 32)
	var mirror := CityState.from_dict(host.to_dict())
	var d := Simulation.tick(host)
	Simulation.apply_delta(mirror, d)
	mirror.stats["population"] = 12345
	assert_true(int(host.stats["population"]) != 12345)
