extends TestCase

const M := OverlayData.Mode

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(40, 30)
	s.money = 1000000
	Milestones.unlock_all(s)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 30, "by": 10})
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 0, "y": 7})
	return s

func _px(s: CityState, mode: int, x: int, y: int) -> Color:
	var data := OverlayData.pixels(s, mode)
	var at := s.grid.idx(x, y) * 4
	return Color8(data[at], data[at + 1], data[at + 2], data[at + 3])

func _house(s: CityState, x: int, y: int) -> Dictionary:
	var id := s.add_building(Defs.BType.RES, Rect2i(x, y, 1, 1))
	Utilities.recompute(s)
	return s.buildings[id]

func _rgb_eq(a: Color, b: Color, msg: String) -> void:
	assert_eq([a.r8, a.g8, a.b8], [b.r8, b.g8, b.b8], msg)

func test_buffer_size() -> void:
	assert_eq(OverlayData.pixels(_city(), M.POWER).size(), 40 * 30 * 4)

func test_ramp_ends() -> void:
	_rgb_eq(OverlayData.ramp(0.0), OverlayData.RED, "low")
	_rgb_eq(OverlayData.ramp(0.5), OverlayData.YELLOW, "mid")
	_rgb_eq(OverlayData.ramp(1.0), OverlayData.GREEN, "high")
	_rgb_eq(OverlayData.ramp(7.0), OverlayData.GREEN, "clamped")

func test_power_distinguishes_connected_buildings() -> void:
	var s := _city()
	_house(s, 5, 11)
	_house(s, 35, 25)
	_rgb_eq(_px(s, M.POWER, 5, 11), OverlayData.ON_POWER, "connected")
	_rgb_eq(_px(s, M.POWER, 35, 25), OverlayData.OFF, "isolated")
	assert_eq(_px(s, M.POWER, 20, 20).a8, 0, "empty land stays clear")
	assert_eq(_px(s, M.POWER, 5, 11).a8, OverlayData.ALPHA_SOLID)
	assert_eq(_px(s, M.POWER, 8, 10).a8, OverlayData.ALPHA_ROAD, "network is fainter")

func test_water_overlay_shows_shortage() -> void:
	var s := _city()
	_house(s, 5, 11)
	_rgb_eq(_px(s, M.WATER, 5, 11), OverlayData.OFF, "no pump yet")

func test_power_lines_only_count_for_power() -> void:
	var s := _city()
	Commands.apply(s, {"type": Commands.POWER_LINE, "ax": 12, "ay": 11, "bx": 12, "by": 15})
	assert_true(_px(s, M.POWER, 12, 13).a8 > 0)
	assert_eq(_px(s, M.WATER, 12, 13).a8, 0)

func test_happiness_colours_grown_buildings_only() -> void:
	var s := _city()
	var b := _house(s, 5, 11)
	b["happiness"] = 100
	_rgb_eq(_px(s, M.HAPPINESS, 5, 11), OverlayData.GREEN, "happy")
	b["happiness"] = 0
	_rgb_eq(_px(s, M.HAPPINESS, 5, 11), OverlayData.RED, "miserable")
	assert_eq(_px(s, M.HAPPINESS, 1, 8).a8, 0, "plant has no happiness")

func test_pollution_stronger_near_source() -> void:
	var s := _city()
	Happiness.compute_layers(s)
	var near := _px(s, M.POLLUTION, 3, 8).a8
	var far := _px(s, M.POLLUTION, 9, 8).a8
	assert_true(near > far, "%d vs %d" % [near, far])
	assert_eq(_px(s, M.POLLUTION, 30, 25).a8, 0)

func test_coverage_darkens_with_more_services() -> void:
	var s := _city()
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.PARK, "x": 20, "y": 8})
	Happiness.compute_layers(s)
	_rgb_eq(_px(s, M.COVERAGE, 21, 11), OverlayData.COVER_LOW, "one service")
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POLICE, "x": 22, "y": 8})
	Happiness.compute_layers(s)
	assert_true(_px(s, M.COVERAGE, 21, 11).g8 < OverlayData.COVER_LOW.g8, "two services")

func test_land_value_skips_water() -> void:
	var s := _city()
	s.grid.set_terrain(30, 25, Defs.Terrain.WATER)
	Happiness.compute_layers(s)
	assert_eq(_px(s, M.LAND_VALUE, 30, 25).a8, 0)
	assert_true(_px(s, M.LAND_VALUE, 20, 25).a8 > 0)

func test_every_mode_has_a_legend() -> void:
	for mode in M.values():
		if mode != M.NONE:
			assert_true(OverlayData.legend(mode) != "", str(mode))

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	var view := OverlayView.new()
	view.session = session
	view._ready()
	session.new_game(3, 32, 32)
	var bar: Node = load("res://features/happiness/overlay_bar.tscn").instantiate()
	bar.overlay = view
	bar._ready()
	return [view, bar, session]

func _done(r: Array) -> void:
	r[1].free()
	r[0].free()
	r[2].free()

func test_button_turns_mode_on_and_off() -> void:
	var r := _rig()
	r[1].buttons[M.POLLUTION].pressed.emit()
	assert_eq(r[0].mode, M.POLLUTION)
	assert_true(r[1].buttons[M.POLLUTION].button_pressed)
	assert_eq(r[1].get_node("%Legend").text, OverlayData.legend(M.POLLUTION))
	r[1].buttons[M.POLLUTION].pressed.emit()
	assert_eq(r[0].mode, M.NONE)
	assert_true(not r[1].get_node("%Legend").visible)
	_done(r)

func test_switching_lights_only_one_button() -> void:
	var r := _rig()
	r[1].buttons[M.POWER].pressed.emit()
	r[1].buttons[M.WATER].pressed.emit()
	assert_eq(r[0].mode, M.WATER)
	assert_true(not r[1].buttons[M.POWER].button_pressed)
	_done(r)

func test_buildings_receive_the_overlay() -> void:
	var r := _rig()
	var body := BuildingFactory.body_material()
	var glass := BuildingFactory.glass_material()
	r[0].set_mode(M.HAPPINESS)
	assert_eq(body.get_shader_parameter("overlay_strength"), 1.0)
	assert_eq(glass.get_shader_parameter("overlay_strength"), 1.0)
	assert_true(body.get_shader_parameter("overlay_tiles") != null, "texture handed over")
	r[0].set_mode(M.NONE)
	assert_eq(body.get_shader_parameter("overlay_strength"), 0.0, "normal look restored")
	_done(r)
