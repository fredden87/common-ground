extends TestCase

func _state() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(40, 30)
	s.money = 1000000
	Milestones.unlock_all(s)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 39, "by": 10})
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 0, "y": 7})
	return s

func _house(s: CityState, x: int, y: int, extra: Dictionary = {}) -> Dictionary:
	var id := s.add_building(Defs.BType.RES, Rect2i(x, y, 1, 1), extra)
	Utilities.recompute(s)
	return s.buildings[id]

func _sum(items: Array) -> int:
	var n := 0
	for it in items:
		n += it[1]
	return n

func _label(items: Array, name: String) -> int:
	for it in items:
		if it[0] == name:
			return it[1]
	return 0

func test_breakdown_adds_up_to_happiness_in_varied_situations() -> void:
	var s := _state()
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POLICE, "x": 20, "y": 8})
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.PARK, "x": 24, "y": 8})
	var cases := [_house(s, 22, 11), _house(s, 35, 11), _house(s, 3, 11), _house(s, 30, 25)]
	for tax in [0, 9, 20]:
		s.tax_rate = tax
		Happiness.update(s)
		for b: Dictionary in cases:
			assert_eq(clampi(_sum(Happiness.breakdown(s, b)), 0, 100), int(b["happiness"]), "tax %d at %d,%d" % [tax, b["x"], b["y"]])

func test_breakdown_names_causes_and_omits_zeroes() -> void:
	var s := _state()
	var lonely := _house(s, 30, 25)
	Happiness.update(s)
	var items := Happiness.breakdown(s, lonely)
	assert_eq(_label(items, "Base"), Defs.HAPPINESS_BASE)
	assert_eq(_label(items, "No power"), -Defs.HAPPINESS_NO_POWER)
	assert_eq(_label(items, "No water"), -Defs.HAPPINESS_NO_WATER)
	for it in items:
		assert_true(it[0] != "Police", "nothing covers this house")

func test_titles_follow_level() -> void:
	assert_eq(InfoData.title({"type": Defs.BType.RES, "level": 1}), "House")
	assert_eq(InfoData.title({"type": Defs.BType.COM, "level": 3}), "Glass tower")
	assert_eq(InfoData.title({"type": Defs.BType.CLINIC, "level": 1}), "Clinic")

func test_subtitle_shows_abandoned() -> void:
	assert_eq(InfoData.subtitle({"type": Defs.BType.RES, "level": 2, "abandoned": 0}), "Residential · Level 2 of 3")
	assert_eq(InfoData.subtitle({"type": Defs.BType.IND, "level": 1, "abandoned": 1}), "Industrial · Abandoned")

func test_rows_report_utilities() -> void:
	var s := _state()
	var near := _house(s, 5, 11, {"pop": 6})
	var far := _house(s, 30, 25)
	var r := InfoData.rows(s, near)
	assert_true(r.has(["Residents", "6"]))
	assert_true(r.has(["Power", "Connected"]))
	assert_true(r.has(["Water", "No water"]))
	assert_true(InfoData.rows(s, far).has(["Power", "No power"]))

func test_placed_rows() -> void:
	var s := _state()
	var plant := s.building_at(1, 8)
	var r := InfoData.rows(s, plant)
	assert_true(r.has(["City grid", "%d / %d used" % [int(s.stats["power_used"]), Defs.POWER_PLANT_CAPACITY]]), str(r))
	assert_true(r.has(["Upkeep", "$300 / month"]))

func test_signed() -> void:
	assert_eq(InfoData.signed(8), "+8")
	assert_eq(InfoData.signed(-12), "-12")

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(3, 32, 32)
	session.state.money = 1000000
	session.state.grid.terrain.fill(Defs.Terrain.GRASS)
	var tools := ToolController.new()
	tools.session = session
	var panel: Node = load("res://features/inspector/info_panel.tscn").instantiate()
	panel.session = session
	panel.tools = tools
	panel._ready()
	return [panel, tools, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()
	r[2].free()

func _click(tools: ToolController, tile: Vector2i) -> void:
	tools.set_hover(tile)
	tools.press()

func test_click_opens_empty_ground_closes() -> void:
	var r := _rig()
	var id: int = r[2].state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	assert_true(not r[0].visible)
	_click(r[1], Vector2i(5, 5))
	assert_eq(r[0].selected_id, id)
	assert_true(r[0].visible)
	assert_eq(r[0].get_node("%Title").text, "House")
	_click(r[1], Vector2i(9, 9))
	assert_true(not r[0].visible)
	_done(r)

func test_clicks_with_a_tool_active_do_not_inspect() -> void:
	var r := _rig()
	r[2].state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	r[1].set_tool(ToolController.Tool.ROAD)
	_click(r[1], Vector2i(5, 5))
	assert_true(not r[0].visible)
	_done(r)

func test_panel_closes_when_building_is_gone_and_tracks_level() -> void:
	var r := _rig()
	var id: int = r[2].state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	_click(r[1], Vector2i(5, 5))
	r[2].state.buildings[id]["level"] = 3
	r[2].stats_changed.emit()
	assert_eq(r[0].get_node("%Title").text, "Apartments")
	r[2].state.remove_building(id)
	r[2].stats_changed.emit()
	assert_true(not r[0].visible)
	_done(r)

func test_placed_building_hides_happiness() -> void:
	var r := _rig()
	r[2].state.add_building(Defs.BType.PARK, Rect2i(5, 5, 2, 2))
	_click(r[1], Vector2i(6, 6))
	assert_true(not r[0].get_node("%HappinessBox").visible)
	_done(r)
