extends TestCase

func test_world_to_tile() -> void:
	assert_eq(TilePicker.world_to_tile(Vector3(0.0, 0.0, 0.0)), Vector2i(0, 0))
	assert_eq(TilePicker.world_to_tile(Vector3(3.99, 0.0, 4.01)), Vector2i(0, 1))
	assert_eq(TilePicker.world_to_tile(Vector3(-0.01, 0.0, 8.0)), Vector2i(-1, 2))

func test_center_roundtrip() -> void:
	var t := Vector2i(17, 42)
	assert_eq(TilePicker.world_to_tile(TilePicker.tile_center(t)), t)

func test_straight_down_ray() -> void:
	var g := Grid.new(16, 16)
	assert_eq(TilePicker.ray_to_tile(Vector3(10, 50, 22), Vector3.DOWN, g), Vector2i(2, 5))

func test_oblique_ray_hits_plane_point() -> void:
	var g := Grid.new(32, 32)
	var dir := Vector3(1, -1, 0).normalized()
	assert_eq(TilePicker.ray_to_tile(Vector3(10, 20, 6), dir, g), Vector2i(7, 1))

func test_misses() -> void:
	var g := Grid.new(16, 16)
	assert_eq(TilePicker.ray_to_tile(Vector3(10, 50, 10), Vector3.UP, g), TilePicker.NO_TILE, "upward")
	assert_eq(TilePicker.ray_to_tile(Vector3(10, 50, 10), Vector3(1, 0, 0), g), TilePicker.NO_TILE, "parallel")
	assert_eq(TilePicker.ray_to_tile(Vector3(-20, 50, 10), Vector3.DOWN, g), TilePicker.NO_TILE, "off map")
	assert_eq(TilePicker.ray_to_tile(Vector3(10, -5, 10), Vector3.DOWN, g), TilePicker.NO_TILE, "below ground")

func test_set_hover_emits_once() -> void:
	var p := TilePicker.new()
	var got: Array = []
	p.hovered_changed.connect(func(t: Vector2i) -> void: got.append(t))
	p.set_hover(Vector2i(3, 4))
	p.set_hover(Vector2i(3, 4))
	assert_eq(got, [Vector2i(3, 4)])
	p.free()
