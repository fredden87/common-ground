extends TestCase

const DIR := "user://test_session_saves"

func _session() -> Node:
	var g: Node = load("res://scripts/game_session.gd").new()
	g.new_game(4, 48, 48)
	g.state.money = 1000000
	for x in 48:
		g.state.grid.set_terrain(x, 20, Defs.Terrain.GRASS)
	return g

func _road() -> Dictionary:
	return {"type": Commands.ROAD_LINE, "ax": 2, "ay": 20, "bx": 30, "by": 20}

func test_new_game_ready_and_signals() -> void:
	var g: Node = load("res://scripts/game_session.gd").new()
	var got: Array = []
	g.city_changed.connect(func() -> void: got.append("city"))
	g.stats_changed.connect(func() -> void: got.append("stats"))
	assert_true(not g.has_city())
	assert_eq(g.submit(_road()), "No city")
	g.new_game(4, 48, 48)
	assert_eq(got, ["city", "stats"])
	assert_eq(g.state.land_value.size(), 48 * 48, "derived layers ready")
	g.free()

func test_submit_applies_and_stamps_player() -> void:
	var g := _session()
	var rects: Array = []
	var applied: Array = []
	g.tiles_changed.connect(func(r: Rect2i) -> void: rects.append(r))
	g.command_applied.connect(func(c: Dictionary) -> void: applied.append(c))
	assert_eq(g.submit(_road()), "")
	assert_true(g.state.grid.is_road(10, 20))
	assert_eq(rects.size(), 1)
	assert_true(rects[0].has_point(Vector2i(10, 20)))
	assert_eq(applied[0]["player_id"], Defs.LOCAL_PLAYER_ID)
	g.free()

func test_rejected_command_reports_reason() -> void:
	var g := _session()
	var reasons: Array = []
	g.command_rejected.connect(func(r: String, _c: Dictionary) -> void: reasons.append(r))
	var before: int = g.state.money
	var err: String = g.submit({"type": "nope"})
	assert_eq(err, "Unknown command")
	assert_eq(reasons, ["Unknown command"])
	assert_eq(g.state.money, before)
	g.free()

func test_advance_respects_speed() -> void:
	var g := _session()
	assert_eq(g.advance(Defs.TICK_SECONDS * 0.5), 0, "not yet")
	assert_eq(g.advance(Defs.TICK_SECONDS * 0.5), 1, "accumulates")
	assert_eq(g.state.day, 1)
	g.submit({"type": Commands.SET_SPEED, "speed": 2})
	assert_eq(g.advance(Defs.TICK_SECONDS), 2, "2x")
	g.submit({"type": Commands.SET_SPEED, "speed": 0})
	assert_eq(g.advance(100.0), 0, "paused")
	assert_eq(g.state.day, 3)
	g.free()

func test_long_frame_drops_backlog() -> void:
	var g := _session()
	assert_eq(g.advance(100.0), Defs.MAX_TICKS_PER_FRAME)
	assert_eq(g.advance(0.0), 0, "backlog gone")
	g.free()

func test_toggle_pause_restores_speed() -> void:
	var g := _session()
	g.submit({"type": Commands.SET_SPEED, "speed": 4})
	g.toggle_pause()
	assert_eq(g.state.speed, 0)
	g.toggle_pause()
	assert_eq(g.state.speed, 4)
	g.free()

func test_ticked_signal_and_milestone() -> void:
	var g := _session()
	g.state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1), {"pop": 150})
	var deltas: Array = []
	var names: Array = []
	g.ticked.connect(func(d: Dictionary) -> void: deltas.append(d))
	g.milestone_reached.connect(func(n: String) -> void: names.append(n))
	g.advance(Defs.TICK_SECONDS)
	assert_eq(deltas.size(), 1)
	assert_eq(names, ["Village"])
	g.free()

func test_save_and_load() -> void:
	var g := _session()
	g.submit(_road())
	var sum: String = g.state.checksum()
	assert_eq(g.save_game("slot", DIR), "")
	g.submit({"type": Commands.BULLDOZE_RECT, "x": 2, "y": 20, "w": 5, "h": 1})
	assert_true(g.state.checksum() != sum)
	assert_eq(g.load_game("slot", DIR), "")
	assert_eq(g.state.checksum(), sum)
	var cur: String = g.state.checksum()
	assert_true(g.load_game("missing", DIR) != "")
	assert_eq(g.state.checksum(), cur, "failed load keeps city")
	SaveSystem.delete_save("slot", DIR)
	g.free()
