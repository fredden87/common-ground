extends TestCase

const DIR := "user://test_pause_saves"

func _pause() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(3, 24, 24)
	var m: Node = load("res://app/pause_menu.tscn").instantiate()
	m.session = session
	m.save_dir = DIR
	m._ready()
	return [m, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()

func _esc(m: Node) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	m._unhandled_key_input(e)

func test_esc_pauses_and_restores_speed() -> void:
	var r := _pause()
	r[1].submit({"type": Commands.SET_SPEED, "speed": 4})
	_esc(r[0])
	assert_true(r[0].visible)
	assert_eq(r[1].state.speed, 0)
	_esc(r[0])
	assert_true(not r[0].visible)
	assert_eq(r[1].state.speed, 4)
	_done(r)

func test_a_paused_game_stays_paused() -> void:
	var r := _pause()
	r[1].submit({"type": Commands.SET_SPEED, "speed": 0})
	r[0].open()
	r[0].close()
	assert_eq(r[1].state.speed, 0)
	_done(r)

func test_load_button_needs_a_save() -> void:
	var r := _pause()
	r[0].open()
	assert_true(r[0].get_node("%Load").disabled)
	r[1].save_game("one", DIR)
	r[0].refresh_load()
	assert_true(not r[0].get_node("%Load").disabled)
	SaveSystem.delete_save("one", DIR)
	_done(r)

func test_close_after_load_keeps_the_loaded_speed() -> void:
	var r := _pause()
	r[1].submit({"type": Commands.SET_SPEED, "speed": 4})
	r[0].open()
	r[0].close_after_load()
	assert_eq(r[1].state.speed, 0, "doesn't reapply the old city's speed")
	_done(r)

func test_buttons_emit() -> void:
	var r := _pause()
	var got: Array = []
	r[0].settings_requested.connect(func() -> void: got.append("s"))
	r[0].save_requested.connect(func() -> void: got.append("v"))
	r[0].quit_requested.connect(func() -> void: got.append("q"))
	r[0].get_node("%Settings").pressed.emit()
	r[0].get_node("%Save").pressed.emit()
	r[0].get_node("%Quit").pressed.emit()
	assert_eq(got, ["s", "v", "q"])
	_done(r)
