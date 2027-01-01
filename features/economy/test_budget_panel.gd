extends TestCase

func _plot() -> Rect2:
	return Rect2(40, 20, 200, 100)

func test_nice_max() -> void:
	assert_eq(BudgetChart.nice_max(0.0), 100.0)
	assert_true(is_equal_approx(BudgetChart.nice_max(830.0), 1000.0))
	assert_true(is_equal_approx(BudgetChart.nice_max(1200.0), 2000.0))
	assert_true(is_equal_approx(BudgetChart.nice_max(3100.0), 5000.0))
	assert_true(is_equal_approx(BudgetChart.nice_max(5000.0), 5000.0), "exact stays")

func test_points_span_the_plot() -> void:
	var p := _plot()
	assert_eq(BudgetChart.point_at(0, 3, 0.0, 100.0, p), Vector2(40, 120), "first month, zero")
	assert_eq(BudgetChart.point_at(2, 3, 100.0, 100.0, p), Vector2(240, 20), "last month, top")
	assert_eq(BudgetChart.point_at(0, 1, 50.0, 100.0, p).x, 140.0, "lone month centred")

func test_hover_finds_nearest_month() -> void:
	var p := _plot()
	assert_eq(BudgetChart.hover_index(40.0, 5, p), 0)
	assert_eq(BudgetChart.hover_index(145.0, 5, p), 2)
	assert_eq(BudgetChart.hover_index(240.0, 5, p), 4)
	assert_eq(BudgetChart.hover_index(10.0, 5, p), -1, "over the axis labels")
	assert_eq(BudgetChart.hover_index(100.0, 0, p), -1, "no data")

func test_tooltip_stays_inside() -> void:
	var p := _plot()
	assert_eq(BudgetChart.tooltip_x(60.0, 80.0, p), 66.0, "room on the right")
	assert_eq(BudgetChart.tooltip_x(230.0, 80.0, p), 144.0, "flips left")

func test_short_money() -> void:
	assert_eq(BudgetChart.short_money(500.0), "$500")
	assert_eq(BudgetChart.short_money(2000.0), "$2k")
	assert_eq(BudgetChart.short_money(2500.0), "$2.5k")
	assert_eq(BudgetChart.short_money(3000000.0), "$3M")

func test_rows_show_net_with_sign() -> void:
	var est := {"tax_res": 200, "tax_com": 100, "tax_ind": 50, "income": 350,
		"upkeep_roads": 10, "upkeep_power": 302, "upkeep_water": 0, "upkeep_services": 150, "expenses": 462}
	var rows := BudgetData.rows(est)
	assert_eq(rows[rows.size() - 1][1], "-$112")
	assert_true(rows.has(["Total income", "$350", BudgetData.Kind.TOTAL]))

func test_money_text() -> void:
	assert_eq(BudgetData.money(12500), "$12,500")
	assert_eq(BudgetData.signed_money(1200), "+$1,200")
	assert_eq(BudgetData.signed_money(0), "$0")

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(3, 32, 32)
	var hud: Node = load("res://app/hud.tscn").instantiate()
	hud.session = session
	hud._ready()
	var panel: Node = load("res://features/economy/budget_panel.tscn").instantiate()
	panel.session = session
	panel._ready()
	hud.budget_pressed.connect(panel.toggle)  # as main does
	return [panel, hud, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()
	r[2].free()

func test_hud_button_toggles() -> void:
	var r := _rig()
	assert_true(not r[0].visible)
	r[1].get_node("%Budget").pressed.emit()
	assert_true(r[0].visible)
	r[1].get_node("%Budget").pressed.emit()
	assert_true(not r[0].visible)
	_done(r)

func test_b_key_toggles() -> void:
	var r := _rig()
	var e := InputEventKey.new()
	e.keycode = KEY_B
	e.pressed = true
	r[0]._unhandled_key_input(e)
	assert_true(r[0].visible)
	_done(r)

func test_slider_changes_tax_through_a_command() -> void:
	var r := _rig()
	var seen: Array = []
	r[2].command_applied.connect(func(c: Dictionary) -> void: seen.append(c["type"]))
	r[0].toggle()
	r[0].get_node("%Tax").value_changed.emit(14.0)  # a Range outside the tree doesn't emit
	assert_eq(r[2].state.tax_rate, 14)
	assert_eq(seen, [Commands.SET_TAX])
	assert_eq(r[0].get_node("%TaxValue").text, "14%")
	_done(r)

func test_refresh_does_not_echo_a_command() -> void:
	var r := _rig()
	r[2].state.tax_rate = 5
	r[0].toggle()
	var seen: Array = []
	r[2].command_applied.connect(func(c: Dictionary) -> void: seen.append(c))
	r[2].stats_changed.emit()
	assert_eq(r[0].get_node("%Tax").value, 5.0)
	assert_eq(seen.size(), 0)
	_done(r)

func test_chart_gets_history() -> void:
	var r := _rig()
	r[2].state.history = {"income": [10, 20], "expenses": [5, 6]}
	r[0].toggle()
	assert_eq(r[0].get_node("%Chart").income, [10, 20])
	assert_eq(r[0].get_node("%Chart").expenses, [5, 6])
	_done(r)
