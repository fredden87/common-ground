extends TestCase

static var _report: Dictionary = {}
static var _session: Node = null

## The build is slow, so all tests share one run.
func _built() -> Node:
	if _session == null:
		_session = load("res://scripts/game_session.gd").new()
		_report = DemoCity.build(_session, 240)
	return _session

func _count(s: Node, bt: int) -> int:
	var n := 0
	for b in s.state.buildings.values():
		if int(b["type"]) == bt:
			n += 1
	return n

func test_every_planned_command_is_accepted() -> void:
	_built()
	assert_eq(_report["failures"], [] as Array[String])

func test_city_has_all_zones_and_population() -> void:
	var s := _built()
	assert_true(_count(s, Defs.BType.RES) > 50, "houses %d" % _count(s, Defs.BType.RES))
	assert_true(_count(s, Defs.BType.COM) > 15, "shops %d" % _count(s, Defs.BType.COM))
	assert_true(_count(s, Defs.BType.IND) > 15, "industry %d" % _count(s, Defs.BType.IND))
	assert_true(int(s.state.stats["population"]) > 500)

func test_utilities_work_so_buildings_level_up() -> void:
	var s := _built()
	assert_true(_count(s, Defs.BType.WATER_PUMP) >= 1)
	assert_true(int(s.state.stats["water_used"]) > 0, "water reaches buildings")
	var levels: Dictionary = {}
	for b in s.state.buildings.values():
		if Defs.is_grown(int(b["type"])):
			levels[int(b["level"])] = true
	assert_true(levels.has(2), "levelled up: %s" % str(levels.keys()))

func test_services_built() -> void:
	var s := _built()
	for bt in [Defs.BType.POLICE, Defs.BType.CLINIC, Defs.BType.FIRE, Defs.BType.SCHOOL, Defs.BType.PARK]:
		assert_true(_count(s, bt) >= 1, "service %d" % bt)

func test_area_has_no_water() -> void:
	var s := _built()
	var a: Rect2i = _report["area"]
	assert_true(a.has_area())
	for y in range(a.position.y, a.end.y):
		for x in range(a.position.x, a.end.x):
			assert_true(s.state.grid.get_terrain(x, y) != Defs.Terrain.WATER)

## Must stay last: frees the session the tests above share.
func test_zz_release_shared_session() -> void:
	if _session != null:
		_session.free()
		_session = null
