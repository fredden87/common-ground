extends TestCase

const PATH := "user://test_settings.json"
const DIR := "user://test_pause_saves"

func _rm(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)

func test_values_clamped() -> void:
	var s := GameSettings.new()
	s.set_volume(4.0)
	s.set_ui_scale(9.0)
	s.set_quality(7)
	assert_eq(s.volume, 1.0)
	assert_eq(s.ui_scale, UiScale.MAX_SCALE)
	assert_eq(s.quality, GameSettings.Quality.HIGH)

func test_roundtrip() -> void:
	var s := GameSettings.new()
	s.set_volume(0.25)
	s.set_ui_scale(1.5)
	s.edge_scroll = true
	s.set_quality(GameSettings.Quality.LOW)
	assert_true(s.save(PATH))
	var r := GameSettings.load_from(PATH)
	assert_eq(r.volume, 0.25)
	assert_eq(r.ui_scale, 1.5)
	assert_eq(r.edge_scroll, true)
	assert_eq(r.quality, GameSettings.Quality.LOW)
	_rm(PATH)

func test_damaged_or_odd_file_is_safe() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string('{"volume": "loud", "ui_scale": 99, "quality": "x", "edge_scroll": "yes"}')
	f.close()
	var r := GameSettings.load_from(PATH)
	assert_eq(r.volume, 1.0)
	assert_eq(r.ui_scale, UiScale.MAX_SCALE)
	assert_eq(r.quality, GameSettings.Quality.HIGH)
	assert_eq(r.edge_scroll, false)
	f = FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	assert_eq(GameSettings.load_from(PATH).ui_scale, 1.0)
	_rm(PATH)

func test_quality_turns_effects_on_and_off() -> void:
	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	GameSettings.apply_quality(GameSettings.Quality.LOW, env, sun)
	assert_true(not sun.shadow_enabled and not env.glow_enabled and not env.ssao_enabled, "low")
	GameSettings.apply_quality(GameSettings.Quality.MEDIUM, env, sun)
	assert_true(sun.shadow_enabled and env.glow_enabled and not env.ssao_enabled, "medium")
	GameSettings.apply_quality(GameSettings.Quality.HIGH, env, sun)
	assert_true(sun.shadow_enabled and env.glow_enabled and env.ssao_enabled, "high")
	sun.free()

func _panel() -> Array:
	var p: Node = load("res://scenes/ui/settings_panel.tscn").instantiate()
	p._ready()
	var s := GameSettings.new()
	p.open(s)
	return [p, s]

func test_panel_edits_and_reports() -> void:
	var r := _panel()
	var hits: Array = []
	r[0].changed.connect(func() -> void: hits.append(1))
	r[0].get_node("%Volume").value_changed.emit(0.4)
	r[0].get_node("%Scale").value_changed.emit(1.25)
	r[0].get_node("%EdgeScroll").toggled.emit(true)
	r[0]._quality_buttons[0].pressed.emit()
	assert_eq(r[1].volume, 0.4)
	assert_eq(r[1].ui_scale, 1.25)
	assert_eq(r[1].edge_scroll, true)
	assert_eq(r[1].quality, GameSettings.Quality.LOW)
	assert_eq(hits.size(), 4)
	assert_true(r[0]._quality_buttons[0].button_pressed)
	assert_true(not r[0]._quality_buttons[2].button_pressed)
	assert_eq(r[0].get_node("%ScaleValue").text, "125%")
	r[0].free()

func test_panel_shows_current_values_and_closes() -> void:
	var p: Node = load("res://scenes/ui/settings_panel.tscn").instantiate()
	p._ready()
	var s := GameSettings.new()
	s.set_volume(0.5)
	p.open(s)
	assert_eq(p.get_node("%Volume").value, 0.5)
	var got: Array = []
	p.closed.connect(func() -> void: got.append(1))
	p.get_node("%Back").pressed.emit()
	assert_true(not p.visible)
	assert_eq(got.size(), 1)
	p.free()

func _pause() -> Array:
	var session: Node = load("res://scripts/game_session.gd").new()
	session.new_game(3, 24, 24)
	var m: Node = load("res://scenes/ui/pause_menu.tscn").instantiate()
	m.session = session
	m.save_dir = DIR
	m._ready()
	return [m, session]

func _done(r: Array) -> void:
	_rm(SaveSystem.path_for("quicksave", DIR))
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

func test_save_then_load_restores_and_keeps_speed() -> void:
	var r := _pause()
	r[1].submit({"type": Commands.SET_SPEED, "speed": 2})
	r[0].open()
	assert_true(r[0].get_node("%Load").disabled, "nothing saved yet")
	r[0].get_node("%Save").pressed.emit()
	assert_eq(r[0].get_node("%Status").text, "City saved.")
	assert_true(not r[0].get_node("%Load").disabled)
	assert_eq(r[1].state.speed, 0, "saving doesn't unpause")
	var money: int = r[1].state.money
	r[1].state.money = 5
	r[0].get_node("%Load").pressed.emit()
	assert_eq(r[1].state.money, money)
	assert_eq(r[1].state.speed, 2, "the save keeps the running speed")
	assert_true(not r[0].visible)
	_done(r)

func test_buttons_emit() -> void:
	var r := _pause()
	var got: Array = []
	r[0].settings_requested.connect(func() -> void: got.append("s"))
	r[0].quit_requested.connect(func() -> void: got.append("q"))
	r[0].get_node("%Settings").pressed.emit()
	r[0].get_node("%Quit").pressed.emit()
	assert_eq(got, ["s", "q"])
	_done(r)
