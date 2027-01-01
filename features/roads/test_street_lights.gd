extends TestCase

func _roads(cells: Array[Vector2i]) -> Grid:
	var g := Grid.new(16, 16)
	g.terrain.fill(Defs.Terrain.GRASS)
	for c in cells:
		g.set_net(c.x, c.y, Defs.Net.ROAD)
	return g

func _line() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(2, 12):
		out.append(Vector2i(x, 5))
	return out

func test_lamps_sit_on_straights_at_intervals() -> void:
	var g := _roads(_line())
	var spots := StreetLights.lamp_spots(g)
	assert_true(spots.size() >= 2)
	for t in spots:
		var tile := Vector2i(int(t.origin.x / 4.0), int(t.origin.z / 4.0))
		assert_true(g.is_road(tile.x, tile.y), "post is inside the road tile's sidewalk")
		assert_eq(tile.y, 5)
		var arm_tip: Vector3 = t * Vector3(StreetLights.ARM_LENGTH, 0.0, 0.0)
		var centre_z: float = 5.5 * 4.0
		assert_true(absf(arm_tip.z - centre_z) < absf(t.origin.z - centre_z), "arm reaches over the road")

func test_no_lamp_on_a_junction() -> void:
	var cells := _line()
	for y in range(3, 8):
		cells.append(Vector2i(6, y))
	var g := _roads(cells)
	for t in StreetLights.lamp_spots(g):
		var tile := Vector2i(int(t.origin.x / 4.0), int(t.origin.z / 4.0))
		assert_true(tile != Vector2i(6, 5))
