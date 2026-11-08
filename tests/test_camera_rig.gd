extends TestCase
## Camera maths; the rig is not in a tree, so _camera stays null and only targets move.

func _rig() -> CameraRig:
	var r := CameraRig.new()
	r.target_focus = Vector3(100, 0, 100)
	r.target_yaw = 0.0
	return r

func test_focus_clamped_to_map() -> void:
	var r := _rig()
	var m := r.map_size_world
	assert_eq(r.clamp_focus(Vector3(-5, 9, m + 50)), Vector3(0, 0, m))
	r.target_focus = Vector3(1, 0, 1)
	r.pan(Vector2(-500, 500))
	assert_true(r.target_focus.x == 0.0 and r.target_focus.z == 0.0, str(r.target_focus))
	r.free()

func test_pan_follows_yaw() -> void:
	var r := _rig()
	assert_true(r.pan_vector(Vector2(0, 1)).is_equal_approx(Vector3(0, 0, -1)), "forward at yaw 0")
	assert_true(r.pan_vector(Vector2(1, 0)).is_equal_approx(Vector3(1, 0, 0)), "right at yaw 0")
	r.target_yaw = PI * 0.5
	assert_true(r.pan_vector(Vector2(0, 1)).is_equal_approx(Vector3(-1, 0, 0)), "forward at yaw 90")
	r.free()

func test_zoom_and_pitch_limits() -> void:
	var r := _rig()
	for i in 200:
		r.zoom(1.0)
	assert_eq(r.target_distance, CameraRig.DISTANCE_MAX)
	for i in 200:
		r.zoom(-1.0)
	assert_eq(r.target_distance, CameraRig.DISTANCE_MIN)
	r.orbit(0.0, 100.0)
	assert_eq(r.target_pitch, CameraRig.PITCH_MAX)
	r.orbit(0.0, -100.0)
	assert_eq(r.target_pitch, CameraRig.PITCH_MIN)
	r.free()

func test_yaw_takes_short_way_across_wrap() -> void:
	var r := _rig()
	r.target_yaw = PI - 0.05
	r.orbit(0.0, 0.0)
	r.step_smoothing(100.0)
	r.orbit(0.1, 0.0)  # crosses +PI → near −PI
	assert_true(r.target_yaw < 0.0, "wrapped")
	r.step_smoothing(0.016)
	assert_true(absf(wrapf(r.target_yaw - r._yaw, -PI, PI)) < 0.11, "no long spin")
	assert_true(absf(r.target_yaw - r._yaw) < 0.11, "smoothed yaw unwrapped next to target")
	r.free()

func test_smoothing_converges_and_is_framerate_independent() -> void:
	var a := _rig()
	var b := _rig()
	a.target_distance = 100.0; b.target_distance = 100.0
	a._distance = 300.0; b._distance = 300.0
	a.step_smoothing(0.1)
	for i in 10:
		b.step_smoothing(0.01)
	assert_true(absf(a._distance - b._distance) < 0.001, "%f vs %f" % [a._distance, b._distance])
	a.step_smoothing(100.0)
	assert_true(absf(a._distance - 100.0) < 0.01)
	a.free(); b.free()

func test_offset_height_matches_pitch() -> void:
	var r := _rig()
	r._pitch = deg_to_rad(30.0)
	r._distance = 100.0
	assert_true(absf(r.camera_offset().y - 50.0) < 0.001)
	assert_true(absf(r.camera_offset().length() - 100.0) < 0.001)
	r.free()
