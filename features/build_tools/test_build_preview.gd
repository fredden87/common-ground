extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(24, 24)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 23, "by": 10})
	return s

func _info(s: CityState, cmd: Dictionary) -> Dictionary:
	return BuildPreview.describe(s, cmd)

func test_road_path_tiles_cost_and_colour() -> void:
	var s := _city()
	var i := _info(s, {"type": Commands.ROAD_LINE, "ax": 2, "ay": 2, "bx": 5, "by": 2})
	assert_eq((i["tiles"] as Array).size(), 4)
	assert_true(i["ok"])
	assert_eq(i["label"], "$%d" % (4 * Defs.COST_ROAD))
	assert_eq(i["color"], BuildPreview.COL_BUILD)

func test_invalid_shows_reason_in_red() -> void:
	var s := _city()
	s.grid.set_terrain(3, 2, Defs.Terrain.WATER)
	var i := _info(s, {"type": Commands.ROAD_LINE, "ax": 2, "ay": 2, "bx": 5, "by": 2})
	assert_true(not i["ok"])
	assert_eq(i["label"], "Can't build roads on water")
	assert_eq(i["color"], BuildPreview.COL_INVALID)

func test_zone_shows_only_tiles_that_would_be_zoned() -> void:
	var s := _city()
	var i := _info(s, {"type": Commands.ZONE_RECT, "x": 2, "y": 4, "w": 1, "h": 6, "zone": Defs.Zone.R})
	assert_eq((i["tiles"] as Array).size(), 3, "rows 7..9 only")
	assert_eq(i["color"], BuildPreview.COL_ZONE[Defs.Zone.R])

func test_zone_with_no_eligible_tiles_still_shows_rect() -> void:
	var s := _city()
	var i := _info(s, {"type": Commands.ZONE_RECT, "x": 2, "y": 0, "w": 2, "h": 2, "zone": Defs.Zone.C})
	assert_eq((i["tiles"] as Array).size(), 4)
	assert_true(not i["ok"])

func test_footprint_clipped_to_map() -> void:
	var s := _city()
	var i := _info(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 22, "y": 7})
	assert_eq((i["tiles"] as Array).size(), 6, "2 of 3 columns on the map")
	assert_eq(i["label"], "Out of bounds")

func test_demolish_colour_and_free_label() -> void:
	var s := _city()
	s.grid.set_zone(2, 9, Defs.Zone.R)
	var i := _info(s, {"type": Commands.DEZONE_RECT, "x": 2, "y": 9, "w": 1, "h": 1})
	assert_eq(i["color"], BuildPreview.COL_DEMOLISH)
	assert_eq(i["label"], "Free")

func test_preview_matches_what_apply_changes() -> void:
	var s := _city()
	var cmd := {"type": Commands.ZONE_RECT, "x": 0, "y": 6, "w": 6, "h": 8, "zone": Defs.Zone.I}
	var tiles: Array = _info(s, cmd)["tiles"]
	Commands.apply(s, cmd)
	var zoned := 0
	for y in 24:
		for x in 24:
			if s.grid.get_zone(x, y) == Defs.Zone.I:
				zoned += 1
				assert_true(tiles.has(Vector2i(x, y)), "unpreviewed zone at %d,%d" % [x, y])
	assert_eq(zoned, tiles.size())
