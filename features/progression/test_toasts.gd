extends TestCase

const K := Notifier.Kind

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(24, 24)
	return s

func _unpowered(s: CityState) -> Dictionary:
	var id := s.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	return s.buildings[id]

func test_counts_only_occupied_unpowered_grown() -> void:
	var s := _city()
	var b := _unpowered(s)
	s.add_building(Defs.BType.PARK, Rect2i(8, 8, 2, 2))
	assert_eq(Notifier.unpowered_count(s), 1)
	b["abandoned"] = 1
	assert_eq(Notifier.unpowered_count(s), 0)

func test_warns_once_then_only_reminds() -> void:
	var s := _city()
	_unpowered(s)
	var n := Notifier.new()
	s.day = Notifier.CHECK_EVERY_DAYS
	var first := n.check(s)
	assert_eq(first.size(), 1)
	assert_eq(first[0]["kind"], K.WARNING)
	assert_eq(first[0]["text"], "1 building has no power.")
	s.day += Notifier.CHECK_EVERY_DAYS
	assert_eq(n.check(s).size(), 0, "no repeat")
	s.day += Notifier.REMIND_AFTER_DAYS
	s.day -= s.day % Notifier.CHECK_EVERY_DAYS
	assert_eq(n.check(s).size(), 1, "reminder")

func test_recovery_rearms_the_warning() -> void:
	var s := _city()
	var b := _unpowered(s)
	var n := Notifier.new()
	s.day = Notifier.CHECK_EVERY_DAYS
	n.check(s)
	s.grid.power[s.grid.idx(b["x"], b["y"])] = 1
	s.day += Notifier.CHECK_EVERY_DAYS
	assert_eq(n.check(s).size(), 0)
	s.grid.power[s.grid.idx(b["x"], b["y"])] = 0
	s.day += Notifier.CHECK_EVERY_DAYS
	assert_eq(n.check(s).size(), 1, "a new outage warns immediately")

func test_bankruptcy_warns_on_transition() -> void:
	var s := _city()
	var n := Notifier.new()
	s.day = 1
	s.stats["bankrupt"] = true
	assert_true(str(n.check(s)[0]["text"]).contains("bankrupt"))
	assert_eq(n.check(s).size(), 0)

func test_milestone_text_lists_unlocks() -> void:
	assert_eq(Notifier.milestone_toast("Town")["text"], "Milestone reached: Town! Unlocked: fire, school.")
	assert_eq(Notifier.milestone_toast("City")["text"], "Milestone reached: City!")

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(3, 24, 24)
	var t: Node = load("res://features/progression/toasts.tscn").instantiate()
	t.session = session
	t._ready()
	return [t, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()

func test_toast_expires() -> void:
	var r := _rig()
	r[1].milestone_reached.emit("City")
	assert_eq(r[0].count(), 1)
	r[0].advance(r[0].LIFETIME - 0.1)
	assert_eq(r[0].count(), 1)
	r[0].advance(0.2)
	assert_eq(r[0].count(), 0)
	_done(r)

func test_duplicates_merge_and_cap_applies() -> void:
	var r := _rig()
	r[1].milestone_reached.emit("City")
	r[1].milestone_reached.emit("City")
	assert_eq(r[0].count(), 1)
	for i in 6:
		r[1].milestone_reached.emit("M%d" % i)
	assert_eq(r[0].count(), r[0].MAX_VISIBLE)
	assert_eq(r[0].text_at(r[0].MAX_VISIBLE - 1), "Milestone reached: M5!", "newest kept")
	_done(r)

func test_ticks_feed_the_notifier() -> void:
	var r := _rig()
	r[1].state.add_building(Defs.BType.RES, Rect2i(3, 3, 1, 1))
	r[1].state.day = Notifier.CHECK_EVERY_DAYS - 1
	r[1].advance(Defs.TICK_SECONDS)
	assert_eq(r[0].count(), 1)
	assert_true(r[0].text_at(0).contains("no power"))
	_done(r)

func test_new_city_clears_messages() -> void:
	var r := _rig()
	r[1].milestone_reached.emit("City")
	r[1].new_game(4, 24, 24)
	assert_eq(r[0].count(), 0)
	_done(r)

func test_toasts_never_block_the_mouse() -> void:
	var r := _rig()
	r[1].milestone_reached.emit("City")
	assert_eq(r[0].mouse_filter, Control.MOUSE_FILTER_IGNORE)
	var panel: Control = r[0]._entries[0]["node"]
	assert_eq(panel.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(panel.get_child(0).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	_done(r)
