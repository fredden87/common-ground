extends TestCase

const HudScript := preload("res://scripts/ui/hud.gd")

func _hud() -> Array:
	var session: Node = load("res://scripts/game_session.gd").new()
	session.new_game(3, 32, 32)
	var hud: Node = load("res://scenes/ui/hud.tscn").instantiate()
	hud.session = session
	hud._ready()  # the runner's tree never delivers _ready, so tests call it themselves
	return [hud, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()

func test_format_number() -> void:
	assert_eq(HudScript.format_number(0), "0")
	assert_eq(HudScript.format_number(999), "999")
	assert_eq(HudScript.format_number(1000), "1,000")
	assert_eq(HudScript.format_number(1234567), "1,234,567")
	assert_eq(HudScript.format_number(-4500), "-4,500")

func test_format_money() -> void:
	assert_eq(HudScript.format_money(50000), "$50,000")
	assert_eq(HudScript.format_money(-1200), "-$1,200")

func test_format_date() -> void:
	var s := CityState.new()
	assert_eq(HudScript.format_date(s), "Jan 1, Year 1")
	s.day = 30 * 12 + 30 * 2 + 11
	assert_eq(HudScript.format_date(s), "Mar 12, Year 2")

func test_shows_state_and_turns_red_in_debt() -> void:
	var r := _hud()
	var hud: Node = r[0]
	var s: Node = r[1]
	s.state.money = 1500
	hud.refresh()
	assert_eq(hud.get_node("%Money").text, "$1,500")
	s.state.money = -20
	hud.refresh()
	assert_eq(hud.get_node("%Money").text, "-$20")
	assert_eq(hud.get_node("%Money").get_theme_color("font_color"), HudScript.COL_DEBT)
	_done(r)

func test_refreshes_when_stats_change() -> void:
	var r := _hud()
	r[1].submit({"type": Commands.SET_TAX, "rate": 12})
	r[1].state.stats["population"] = 2500
	r[1].stats_changed.emit()
	assert_eq(r[0].get_node("%Population").text, "2,500")
	_done(r)

func test_speed_buttons_submit_and_track_state() -> void:
	var r := _hud()
	var hud: Node = r[0]
	hud.get_node("%Speed4").pressed.emit()
	assert_eq(r[1].state.speed, 4)
	assert_true(hud.get_node("%Speed4").button_pressed)
	assert_true(not hud.get_node("%Speed1").button_pressed, "only one speed lit")
	_done(r)

func test_space_toggles_pause() -> void:
	var r := _hud()
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = true
	r[0]._unhandled_key_input(e)
	assert_eq(r[1].state.speed, 0)
	assert_true(r[0].get_node("%Pause").button_pressed)
	r[0]._unhandled_key_input(e)
	assert_eq(r[1].state.speed, 1)
	_done(r)

func test_rci_values_follow_demand() -> void:
	var r := _hud()
	r[1].state.stats["demand_r"] = 0.5
	r[1].state.stats["demand_i"] = -3.0
	r[0].refresh()
	var bars: RciBars = r[0].get_node("%Rci")
	assert_eq(bars.values[0], 0.5)
	assert_eq(bars.values[2], -1.0, "clamped")
	_done(r)
