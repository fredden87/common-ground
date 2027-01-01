extends TestCase

func test_cycle_starts_in_golden_hour_with_a_low_sun() -> void:
	var s := DayCycle.sample(DayCycle.START_TIME)
	assert_eq(s["night"], 0.0)
	var to_light: Vector3 = s["to_light"]
	assert_true(to_light.y > 0.2 and to_light.y < 0.6, "low but above the horizon")
	assert_true((s["sun"] as Color).b < (s["sun"] as Color).r * 0.75, "warm light")

func test_light_always_comes_from_above() -> void:
	for i in 200:
		assert_true(DayCycle.to_light(i / 200.0).y >= 0.1)

func test_night_and_noon() -> void:
	assert_true(float(DayCycle.sample(0.0)["night"]) > 0.9)
	assert_eq(DayCycle.sample(0.5)["night"], 0.0)
	assert_true(float(DayCycle.sample(0.5)["energy"]) > float(DayCycle.sample(0.0)["energy"]) * 4.0)

func test_cycle_has_no_jumps_even_across_midnight() -> void:
	var step: float = 1.0 / 1000.0
	for i in 1000:
		var a := DayCycle.sample(i * step)
		var b := DayCycle.sample((i + 1) * step)
		assert_true(absf(float(a["energy"]) - float(b["energy"])) < 0.12, "energy at %d" % i)
		assert_true(absf(float(a["night"]) - float(b["night"])) < 0.05, "night at %d" % i)

func test_time_wraps() -> void:
	assert_eq(DayCycle.sample(1.25)["energy"], DayCycle.sample(0.25)["energy"])

func test_sun_gone_when_the_moon_takes_over() -> void:
	assert_true(float(DayCycle.sample(0.25)["energy"]) < 0.05, "no visible flip at sunrise")
	assert_true(float(DayCycle.sample(0.75)["energy"]) < 0.05, "no visible flip at sunset")
	assert_true(DayCycle.is_daytime(0.5) and not DayCycle.is_daytime(0.9))

func test_shadow_range_tracks_zoom() -> void:
	assert_eq(WorldLook.shadow_distance_for(1.0), WorldLook.SHADOW_DISTANCE_MIN)
	assert_eq(WorldLook.shadow_distance_for(9999.0), WorldLook.SHADOW_DISTANCE_MAX)
	assert_true(WorldLook.shadow_distance_for(240.0) < 900.0, "default zoom keeps shadows crisp")

func test_far_view_has_hysteresis() -> void:
	assert_true(WorldLook.far_view_after(false, WorldLook.FAR_VIEW_ENTER + 1.0))
	assert_true(not WorldLook.far_view_after(false, WorldLook.FAR_VIEW_ENTER - 1.0))
	var between: float = (WorldLook.FAR_VIEW_ENTER + WorldLook.FAR_VIEW_LEAVE) * 0.5
	assert_true(WorldLook.far_view_after(true, between), "stays far")
	assert_true(not WorldLook.far_view_after(false, between), "stays near")

func test_depth_of_field_only_up_close() -> void:
	assert_eq(WorldLook.dof_amount_for(WorldLook.DOF_START + 1.0), 0.0)
	assert_eq(WorldLook.dof_amount_for(WorldLook.DOF_FULL - 1.0), WorldLook.DOF_MAX_AMOUNT)

func test_grade_is_a_gentle_monotonic_curve() -> void:
	var previous: float = -1.0
	for i in 33:
		var v: float = i / 32.0
		var out: Color = ColorGrade.grade(Color(v, v, v))
		assert_true(out.g >= previous, "monotonic")
		assert_true(absf(out.g - v) < 0.1, "gentle")
		previous = out.g

func test_lut_has_expected_size() -> void:
	var tex := ColorGrade.texture()
	assert_eq(tex.get_width(), ColorGrade.LUT_SIZE)
	assert_eq(tex.get_depth(), ColorGrade.LUT_SIZE)
