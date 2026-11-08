extends TestCase

func test_empty_city() -> void:
	var d := Demand.compute_from(0, 0, 0, Defs.DEFAULT_TAX_RATE)
	assert_true(d["r"] > 0.5, "R strongly positive (%f)" % d["r"])
	assert_true(d["i"] > 0.0, "I positive")
	assert_true(absf(d["c"]) < 0.01, "C neutral")

func test_residents_without_jobs() -> void:
	var d := Demand.compute_from(200, 0, 0, Defs.DEFAULT_TAX_RATE)
	assert_true(d["r"] < 0.0, "R negative without jobs")
	assert_true(d["c"] > 0.5, "C wants shops")
	assert_true(d["i"] > 0.5, "I wants factories")

func test_job_surplus_drives_residential() -> void:
	var d := Demand.compute_from(100, 60, 100, Defs.DEFAULT_TAX_RATE)
	assert_true(d["r"] > 0.5, "R high with job surplus")
	assert_true(d["i"] < 0.0, "I saturated")
	assert_true(d["c"] < 0.0, "C saturated")

func test_balanced_city_near_zero() -> void:
	# pop 1000 → workers 600; jobs: C 250+?; choose C=280, I=300 → want_c=250+45=295, want_i=315
	var d := Demand.compute_from(1000, 280, 300, Defs.DEFAULT_TAX_RATE)
	for k in ["r", "c", "i"]:
		assert_true(absf(d[k]) < 0.1, "%s near zero (%f)" % [k, d[k]])

func test_tax_lowers_demand_and_clamps() -> void:
	var lo := Demand.compute_from(500, 100, 100, 0)
	var hi := Demand.compute_from(500, 100, 100, Defs.MAX_TAX_RATE)
	for k in ["r", "c", "i"]:
		assert_true(hi[k] < lo[k], k)
		assert_true(hi[k] >= -1.0 and lo[k] <= 1.0, "clamped")

func test_update_writes_stats() -> void:
	var s := CityState.new()
	s.grid = Grid.new(10, 10)
	s.add_building(Defs.BType.RES, Rect2i(1, 1, 1, 1), {"pop": 30})
	s.add_building(Defs.BType.COM, Rect2i(2, 1, 1, 1), {"jobs": 8})
	s.add_building(Defs.BType.IND, Rect2i(3, 1, 1, 1), {"jobs": 12})
	Demand.update(s)
	assert_eq(s.stats["population"], 30)
	assert_eq(s.stats["jobs_c"], 8)
	assert_eq(s.stats["jobs_i"], 12)
	assert_true(s.stats.has("demand_r"))
