extends TestCase

func _b(id: int, t: int, x: int, y: int, extra: Dictionary = {}) -> Dictionary:
	var fp := Defs.footprint(t)
	var d := {"id": id, "type": t, "level": 1, "x": x, "y": y, "w": fp.x, "h": fp.y, "abandoned": 0, "seed": 0}
	d.merge(extra, true)
	return d

func test_buckets_swap_remove_keeps_slots_packed() -> void:
	var b := InstanceBuckets.new()
	assert_eq(b.add(10, "k"), 0)
	assert_eq(b.add(11, "k"), 1)
	assert_eq(b.add(12, "k"), 2)
	var r := b.remove(10)
	assert_eq(r["slot"], 0)
	assert_eq(r["moved_id"], 12, "last instance fills the hole")
	assert_eq(b.ids_in("k"), [12, 11])
	assert_eq(b.count_in("k"), 2)
	assert_true(not b.has(10))

func test_buckets_remove_last_moves_nothing() -> void:
	var b := InstanceBuckets.new()
	b.add(1, "k")
	b.add(2, "k")
	assert_eq(b.remove(2)["moved_id"], -1)
	assert_eq(b.size(), 1)

func test_key_uses_level_and_seed_for_grown() -> void:
	assert_eq(BuildingView.bucket_key(_b(1, Defs.BType.RES, 0, 0, {"level": 3, "seed": 6})), Vector3i(Defs.BType.RES, 3, 6 % BuildingFactory.VARIANTS))

func test_key_is_fixed_for_placed() -> void:
	assert_eq(BuildingView.bucket_key(_b(1, Defs.BType.POLICE, 0, 0, {"level": 2, "seed": 3})), Vector3i(Defs.BType.POLICE, 1, 0))

func test_transform_centres_footprint() -> void:
	var t := BuildingView.instance_transform(_b(1, Defs.BType.POWER_PLANT, 10, 20))
	assert_eq(t.origin, Vector3(12.0 * 4.0 - 2.0 + 0.0, 0.0, 21.5 * 4.0))
	assert_eq(t.basis, Basis.IDENTITY, "placed buildings never rotate: footprints may be non-square")

func test_grown_rotation_is_quarter_turns_and_stable() -> void:
	var a := BuildingView.instance_transform(_b(1, Defs.BType.RES, 3, 3, {"seed": 12345}))
	var b := BuildingView.instance_transform(_b(1, Defs.BType.RES, 3, 3, {"seed": 12345}))
	assert_eq(a, b)
	assert_true(a.basis.x.abs().is_equal_approx(Vector3(1, 0, 0)) or a.basis.x.abs().is_equal_approx(Vector3(0, 0, 1)))

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(9, 32, 32)
	session.state.money = 1000000
	session.state.grid.terrain.fill(Defs.Terrain.GRASS)
	var v := BuildingView.new()
	v.session = session
	v.sync_all()
	return [v, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()

func test_commands_sync_placed_and_bulldozed() -> void:
	var r := _rig()
	var v: BuildingView = r[0]
	var s: Node = r[1]
	s.submit({"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 20, "by": 10})
	s.submit({"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 2, "y": 7})
	v.sync_all()
	assert_eq(v.buckets.size(), 1)
	s.submit({"type": Commands.BULLDOZE_RECT, "x": 2, "y": 7, "w": 1, "h": 1})
	v.sync_all()
	assert_eq(v.buckets.size(), 0)
	_done(r)

func test_ticks_track_growth_and_level_changes_move_bucket() -> void:
	var r := _rig()
	var v: BuildingView = r[0]
	var s: Node = r[1]
	s.ticked.connect(v.apply_delta)
	s.submit({"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 30, "by": 10})
	s.submit({"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 1, "y": 7})
	s.submit({"type": Commands.ZONE_RECT, "x": 6, "y": 7, "w": 20, "h": 3, "zone": Defs.Zone.R})
	v.sync_all()
	for i in 40:
		s.advance(Defs.TICK_SECONDS)
	assert_eq(v.buckets.size(), s.state.buildings.size(), "every building tracked")
	assert_true(v.buckets.size() > 5, "something grew")
	for id: int in s.state.buildings:
		assert_eq(v.buckets.key_of(id), BuildingView.bucket_key(s.state.buildings[id]))
	# A level change must change bucket through the delta path alone.
	var id: int = s.state.buildings.keys()[1]
	var b: Dictionary = s.state.buildings[id]
	b["level"] = 3
	v.apply_delta({"removed": [], "added": [], "updated": [b]})
	assert_eq(v.buckets.key_of(id).y, 3)
	_done(r)

func test_collapsed_building_leaves_view() -> void:
	var r := _rig()
	var v: BuildingView = r[0]
	var s: Node = r[1]
	var id: int = s.state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	v.sync_all()
	assert_true(v.buckets.has(id))
	s.state.remove_building(id)
	v.apply_delta({"removed": [id], "added": [], "updated": []})
	assert_true(not v.buckets.has(id))
	_done(r)

func test_abandoning_is_tracked() -> void:
	var r := _rig()
	var v: BuildingView = r[0]
	var s: Node = r[1]
	var id: int = s.state.add_building(Defs.BType.RES, Rect2i(5, 5, 1, 1))
	v.sync_all()
	s.state.buildings[id]["abandoned"] = 1
	v.sync_all()
	assert_true(v._abandoned.has(id))
	s.state.buildings[id]["abandoned"] = 0
	v.sync_all()
	assert_true(not v._abandoned.has(id))
	_done(r)

func test_rise_scale_ends_at_full_size() -> void:
	assert_true(BuildingView.rise_scale(0.0).y < 0.1)
	assert_true(BuildingView.rise_scale(1.0).is_equal_approx(Vector3.ONE))

func test_weathering_is_stable_and_abandoned_is_worst() -> void:
	var b := {"id": 5, "seed": 77}
	assert_eq(BuildingView.instance_custom(b, false), BuildingView.instance_custom(b, false))
	assert_eq(BuildingView.instance_custom(b, true).g, 1.0)
	assert_true(BuildingView.instance_custom(b, false).g <= 0.7)
