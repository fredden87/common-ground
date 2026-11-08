extends TestCase

const PATH := "user://test_profile.json"

func _cleanup() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)

func test_name_is_cleaned() -> void:
	assert_eq(PlayerProfile.clean_name("  Ana  "), "Ana")
	assert_eq(PlayerProfile.clean_name("   "), PlayerProfile.DEFAULT_NAME)
	assert_eq(PlayerProfile.clean_name("x".repeat(40)).length(), PlayerProfile.MAX_NAME_LENGTH)

func test_colour_index_wraps() -> void:
	var p := PlayerProfile.new()
	p.set_color_index(Defs.PLAYER_COLORS.size() + 1)
	assert_eq(p.color_index, 1)
	p.set_color_index(-1)
	assert_eq(p.color_index, Defs.PLAYER_COLORS.size() - 1)

func test_profile_roundtrip() -> void:
	var p := PlayerProfile.new()
	p.set_display_name("Robin")
	p.set_color_index(3)
	assert_true(p.save(PATH))
	var q := PlayerProfile.load_from(PATH)
	assert_eq(q.display_name, "Robin")
	assert_eq(q.color_index, 3)
	_cleanup()

func test_damaged_profile_gives_defaults() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{nope")
	f.close()
	assert_eq(PlayerProfile.load_from(PATH).display_name, PlayerProfile.DEFAULT_NAME)
	_cleanup()
	assert_eq(PlayerProfile.load_from(PATH).color_index, 0, "missing file")

func _rig() -> Array:
	var session: Node = load("res://scripts/game_session.gd").new()
	var menu: Node = load("res://scenes/ui/main_menu.tscn").instantiate()
	menu.session = session
	menu.save_dir = "user://test_menu_saves_none"
	menu._ready()
	return [menu, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()

func test_one_swatch_per_colour_and_selection() -> void:
	var r := _rig()
	assert_eq(r[0].swatches.size(), Defs.PLAYER_COLORS.size())
	r[0].swatches[2].pressed.emit()
	assert_eq(r[1].profile.color_index, 2)
	var box: StyleBoxFlat = r[0].swatches[2].get_theme_stylebox("normal")
	assert_true(box.border_width_left > 0, "selected swatch is ringed")
	box = r[0].swatches[0].get_theme_stylebox("normal")
	assert_eq(box.border_width_left, 0)
	_done(r)

func test_typing_updates_the_profile() -> void:
	var r := _rig()
	r[0].get_node("%NameEdit").text_changed.emit("Sam")
	assert_eq(r[1].profile.display_name, "Sam")
	_done(r)

func test_host_and_quit_emit() -> void:
	var r := _rig()
	var got: Array = []
	r[0].host_requested.connect(func() -> void: got.append("host"))
	r[0].quit_requested.connect(func() -> void: got.append("quit"))
	r[0].get_node("%Host").pressed.emit()
	r[0].get_node("%Quit").pressed.emit()
	assert_eq(got, ["host", "quit"])
	_done(r)

func test_unbuilt_options_are_disabled() -> void:
	var r := _rig()
	assert_true(r[0].get_node("%Join").disabled)
	assert_true(r[0].get_node("%Load").disabled, "nothing saved in this folder")
	assert_true(not r[0].get_node("%Host").disabled)
	_done(r)

func test_locked_camera_ignores_the_player() -> void:
	var rig := CameraRig.new()
	rig.locked = true
	var d: float = rig.target_distance
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP
	e.pressed = true
	rig._unhandled_input(e)
	assert_eq(rig.target_distance, d)
	rig.locked = false
	rig._unhandled_input(e)
	assert_true(rig.target_distance < d)
	rig.free()
