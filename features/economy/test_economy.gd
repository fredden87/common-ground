extends TestCase

func _city() -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(40, 20)
	Milestones.unlock_all(s)
	Commands.apply(s, {"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 19, "by": 10})  # 20 tiles
	Commands.apply(s, {"type": Commands.POWER_LINE, "ax": 20, "ay": 10, "bx": 29, "by": 10})  # 10 tiles
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POWER_PLANT, "x": 0, "y": 7})
	Commands.apply(s, {"type": Commands.PLACE_BUILDING, "btype": Defs.BType.POLICE, "x": 5, "y": 8})
	s.add_building(Defs.BType.RES, Rect2i(10, 11, 1, 1), {"pop": 100})
	s.add_building(Defs.BType.COM, Rect2i(11, 11, 1, 1), {"jobs": 40})
	s.add_building(Defs.BType.IND, Rect2i(12, 11, 1, 1), {"jobs": 20})
	s.money = 10000
	s.tax_rate = 10
	return s

func test_estimate_breakdown() -> void:
	var e := Economy.estimate(_city())
	assert_eq(e["tax_res"], 100 * 20 * 10 / 100)  # 200
	assert_eq(e["tax_com"], 40 * 25 * 10 / 100)   # 100
	assert_eq(e["tax_ind"], 20 * 25 * 10 / 100)   # 50
	assert_eq(e["income"], 350)
	assert_eq(e["upkeep_roads"], 10)
	assert_eq(e["upkeep_power"], 300 + 2)
	assert_eq(e["upkeep_services"], 150)
	assert_eq(e["expenses"], 462)

func test_monthly_balance_and_history() -> void:
	var s := _city()
	var rep := Economy.monthly(s)
	assert_eq(s.money, 10000 + 350 - 462)
	assert_eq(s.history["money"], [s.money])
	assert_eq(s.history["income"], [350])
	assert_eq(s.stats["last_budget"]["expenses"], rep["expenses"])

func test_tax_rate_scales_income_and_clamps() -> void:
	var s := _city()
	var lo := Economy.estimate(s)["income"] as int
	Economy.set_tax_rate(s, 20)
	assert_eq(s.tax_rate, 20)
	assert_eq(Economy.estimate(s)["income"], lo * 2)
	Economy.set_tax_rate(s, 99)
	assert_eq(s.tax_rate, Defs.MAX_TAX_RATE)
	Economy.set_tax_rate(s, -3)
	assert_eq(s.tax_rate, 0)
	assert_eq(Economy.estimate(s)["income"], 0)

func test_history_capped_at_24_months() -> void:
	var s := _city()
	for i in 30:
		Economy.monthly(s)
	assert_eq((s.history["money"] as Array).size(), Economy.HISTORY_MONTHS)
	assert_eq(s.history["money"][-1], s.money)

func test_bankruptcy_after_three_months() -> void:
	var s := _city()
	s.money = -20000
	s.tax_rate = 0
	Economy.monthly(s)
	Economy.monthly(s)
	assert_eq(s.stats["bankrupt"], false)
	Economy.monthly(s)
	assert_eq(s.stats["bankrupt"], true)
	s.money = 100000
	Economy.monthly(s)
	assert_eq(s.stats["bankrupt_months"], 0)

func test_tick_runs_month_end() -> void:
	var s := _city()
	s.day = Defs.DAYS_PER_MONTH - 1
	Simulation.tick(s)
	assert_eq((s.history.get("money", []) as Array).size(), 1)
	Simulation.tick(s)
	assert_eq((s.history.get("money", []) as Array).size(), 1, "only once per month")

func test_set_tax_and_speed_commands() -> void:
	var s := _city()
	assert_eq(Commands.try_apply(s, {"type": Commands.SET_TAX, "rate": 14}), "")
	assert_eq(s.tax_rate, 14)
	assert_eq(Commands.validate(s, {"type": Commands.SET_TAX, "rate": 21}), "Invalid tax rate")
	assert_eq(Commands.try_apply(s, {"type": Commands.SET_SPEED, "speed": 4}), "")
	assert_eq(s.speed, 4)
	assert_eq(Commands.validate(s, {"type": Commands.SET_SPEED, "speed": 3}), "Invalid speed")
