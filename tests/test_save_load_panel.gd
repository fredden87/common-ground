extends TestCase

const DIR := "user://test_panel_saves"
const M := 0  # SAVE
const L := 1  # LOAD

func _clear() -> void:
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			DirAccess.remove_absolute("%s/%s" % [DIR, f])

func _rig() -> Array:
	_clear()
	var session: Node = load("res://scripts/game_session.gd").new()
	session.new_game(3, 24, 24)
	var p: Node = load("res://scenes/ui/save_load_panel.tscn").instantiate()
	p.session = session
	p.save_dir = DIR
	p._ready()
	return [p, session]

func _done(r: Array) -> void:
	_clear()
	r[0].free()
	r[1].free()

func test_day_format() -> void:
	var hud := preload("res://scripts/ui/hud.gd")
	assert_eq(hud.format_day(0), "Jan 1, Year 1")
	assert_eq(hud.format_day(30 * 12 + 30 * 2 + 11), "Mar 12, Year 2")

func test_describe() -> void:
	var script: Script = load("res://scripts/ui/save_load_panel.gd")
	assert_eq(script.describe({"name": "Oslo", "day": 40, "population": 2649}), "Oslo\nFeb 11, Year 1 · Pop 2,649")

func test_saves_named_slot_and_lists_it() -> void:
	var r := _rig()
	var got: Array = []
	r[0].saved.connect(func(n: String) -> void: got.append(n))
	r[0].open(M)
	r[0].get_node("%NameEdit").text = "Oslo"
	r[0].save_now()
	assert_eq(got, ["Oslo"])
	assert_true(not r[0].visible)
	r[0].open(L)
	assert_eq(r[0].slot_buttons.size(), 1)
	assert_true(r[0].slot_buttons[0].text.begins_with("Oslo"))
	_done(r)

func test_empty_name_cannot_save() -> void:
	var r := _rig()
	r[0].open(M)
	r[0].get_node("%NameEdit").text = "   "
	r[0].get_node("%NameEdit").text_changed.emit("   ")
	assert_true(r[0].get_node("%SaveButton").disabled)
	r[0].save_now()
	assert_eq(SaveSystem.list_saves(DIR).size(), 0)
	_done(r)

func test_existing_name_is_labelled_overwrite() -> void:
	var r := _rig()
	r[1].save_game("Oslo", DIR)
	r[0].open(M)
	r[0].get_node("%NameEdit").text = "Oslo"
	r[0].get_node("%NameEdit").text_changed.emit("Oslo")
	assert_eq(r[0].get_node("%SaveButton").text, "Overwrite")
	r[0].get_node("%NameEdit").text = "New"
	r[0].get_node("%NameEdit").text_changed.emit("New")
	assert_eq(r[0].get_node("%SaveButton").text, "Save")
	_done(r)

func test_pressing_a_slot_in_save_mode_fills_the_name() -> void:
	var r := _rig()
	r[1].save_game("Oslo", DIR)
	r[0].open(M)
	r[0].slot_buttons[0].pressed.emit()
	assert_eq(r[0].get_node("%NameEdit").text, "Oslo")
	assert_true(r[0].visible)
	_done(r)

func test_pressing_a_slot_in_load_mode_loads() -> void:
	var r := _rig()
	r[1].state.money = 777
	r[1].save_game("Oslo", DIR)
	r[1].state.money = 5
	var got: Array = []
	r[0].loaded.connect(func() -> void: got.append(1))
	r[0].open(L)
	r[0].slot_buttons[0].pressed.emit()
	assert_eq(r[1].state.money, 777)
	assert_eq(got.size(), 1)
	assert_true(not r[0].visible)
	_done(r)

func test_delete_needs_two_presses() -> void:
	var r := _rig()
	r[1].save_game("Oslo", DIR)
	r[0].open(L)
	r[0].delete_buttons[0].pressed.emit()
	assert_eq(SaveSystem.list_saves(DIR).size(), 1, "first press only arms it")
	assert_eq(r[0].delete_buttons[0].text, "Sure?")
	r[0].delete_buttons[0].pressed.emit()
	assert_eq(SaveSystem.list_saves(DIR).size(), 0)
	r[0]._rebuild()  # deferred in the game; the runner has no frame to flush it
	assert_eq(r[0].slot_buttons.size(), 0)
	assert_true(r[0].get_node("%Empty").visible)
	_done(r)

func test_records_speed_from_before_the_pause() -> void:
	var r := _rig()
	r[1].state.speed = 0
	r[0].open(M, 4)
	r[0].get_node("%NameEdit").text = "Oslo"
	r[0].save_now()
	assert_eq(r[1].state.speed, 0, "the running city stays paused")
	assert_eq(SaveSystem.load_city("Oslo", DIR).speed, 4)
	_done(r)

func test_load_mode_hides_the_name_row() -> void:
	var r := _rig()
	r[0].open(L)
	assert_true(not r[0].get_node("%SaveRow").visible)
	r[0].open(M)
	assert_true(r[0].get_node("%SaveRow").visible)
	_done(r)
