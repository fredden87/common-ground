extends TestCase

const DIR := "user://test_saves"

func setup() -> void:
	_clear()

func _clear() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute("%s/%s" % [DIR, f])

func _grown() -> CityState:
	var s := CityState.create(31, 48, 48)
	s.money = 1000000
	for y in range(20, 28):
		for x in range(10, 40):
			s.grid.set_terrain(x, y, Defs.Terrain.GRASS)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 10, "ay": 24, "bx": 39, "by": 24})
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 10, "y": 21})
	Commands.apply(s, {"type": Commands.ZONE_RECT, "x": 14, "y": 21, "w": 20, "h": 3, "zone": Defs.Zone.R})
	for i in 40:
		Simulation.tick(s)
	return s

func test_roundtrip() -> void:
	var s := _grown()
	assert_true(s.buildings.size() > 1)
	assert_eq(SaveSystem.save(s, "my city", DIR), "")
	var r := SaveSystem.load_city("my city", DIR)
	assert_true(r != null)
	assert_eq(r.checksum(), s.checksum())
	# A loaded city keeps simulating identically.
	Simulation.tick(s)
	Simulation.tick(r)
	assert_eq(r.checksum(), s.checksum(), "after a tick")
	_clear()

func test_list_and_delete() -> void:
	var s := _grown()
	SaveSystem.save(s, "alpha", DIR)
	var saves := SaveSystem.list_saves(DIR)
	assert_eq(saves.size(), 1)
	assert_eq(saves[0]["name"], "alpha")
	assert_eq(saves[0]["day"], s.day)
	assert_eq(saves[0]["population"], int(s.stats["population"]))
	assert_true(SaveSystem.delete_save("alpha", DIR))
	assert_eq(SaveSystem.list_saves(DIR).size(), 0)
	assert_true(SaveSystem.load_city("alpha", DIR) == null, "missing")

func test_rejects_bad_files_and_names() -> void:
	assert_eq(SaveSystem.save(CityState.new(), "   ", DIR), "Save name is empty")
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + "/junk.json", FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	assert_true(SaveSystem.load_city("junk", DIR) == null, "corrupt")
	var old := CityState.new().to_dict()
	old["version"] = CityState.VERSION + 1
	f = FileAccess.open(DIR + "/future.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	assert_true(SaveSystem.load_city("future", DIR) == null, "wrong version")
	assert_eq(SaveSystem.list_saves(DIR).size(), 0, "bad files not listed")
	_clear()

func test_name_cannot_escape_folder() -> void:
	assert_true(SaveSystem.path_for("../../evil", DIR).begins_with(DIR + "/"))
	assert_true(not SaveSystem.path_for("../../evil", DIR).trim_prefix(DIR + "/").contains("/"))
