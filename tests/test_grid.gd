extends TestCase

func test_defaults() -> void:
	var g := Grid.new()
	assert_eq(g.width, Defs.MAP_SIZE)
	assert_eq(g.size(), Defs.MAP_SIZE * Defs.MAP_SIZE)
	assert_eq(g.get_terrain(5, 5), Defs.Terrain.GRASS)
	assert_eq(g.get_building(0, 0), 0)

func test_bounds() -> void:
	var g := Grid.new(8, 4)
	assert_true(g.in_bounds(0, 0))
	assert_true(g.in_bounds(7, 3))
	assert_true(not g.in_bounds(8, 0))
	assert_true(not g.in_bounds(0, 4))
	assert_true(not g.in_bounds(-1, 2))
	assert_eq(g.clip(Rect2i(-2, -2, 5, 20)), Rect2i(0, 0, 3, 4))

func test_set_get_layers_independent() -> void:
	var g := Grid.new(8, 8)
	g.set_terrain(2, 3, Defs.Terrain.WATER)
	g.set_net(2, 3, Defs.Net.ROAD)
	g.set_zone(4, 1, Defs.Zone.C)
	g.set_building(7, 7, 42)
	assert_eq(g.get_terrain(2, 3), Defs.Terrain.WATER)
	assert_eq(g.get_net(2, 3), Defs.Net.ROAD)
	assert_eq(g.get_zone(2, 3), Defs.Zone.NONE)
	assert_eq(g.get_zone(4, 1), Defs.Zone.C)
	assert_eq(g.get_building(7, 7), 42)
	assert_eq(g.pos(g.idx(5, 6)), Vector2i(5, 6))

func test_neighbours() -> void:
	var g := Grid.new(8, 8)
	assert_eq(g.neighbours4(0, 0).size(), 2)
	assert_eq(g.neighbours4(3, 3).size(), 4)
	assert_eq(g.neighbours4(7, 3).size(), 3)
	assert_eq(g.neighbours8(0, 0).size(), 3)
	assert_eq(g.neighbours8(3, 3).size(), 8)
	assert_true(g.neighbours4(0, 0).has(Vector2i(1, 0)))
	assert_true(g.neighbours4(0, 0).has(Vector2i(0, 1)))

func test_road_mask_and_distance() -> void:
	var g := Grid.new(8, 8)
	g.set_net(3, 3, Defs.Net.ROAD)
	g.set_net(4, 3, Defs.Net.ROAD)
	g.set_net(3, 2, Defs.Net.ROAD)
	g.set_net(0, 0, Defs.Net.POWER_LINE)
	assert_eq(g.road_mask(3, 3), 1 | 8)  # E and N
	assert_eq(g.road_mask(1, 0), 0)      # power line isn't road
	assert_true(g.road_within(6, 3, 2))
	assert_true(not g.road_within(7, 7, 3))
	assert_true(g.road_within(3, 6, 3))

func test_rect_touches() -> void:
	var g := Grid.new(10, 10)
	g.set_net(5, 2, Defs.Net.ROAD)
	assert_true(g.rect_touches_road(Rect2i(3, 3, 3, 3)))   # road above top edge
	assert_true(not g.rect_touches_road(Rect2i(6, 3, 2, 2)))  # diagonal only
	g.set_terrain(0, 9, Defs.Terrain.WATER)
	assert_true(g.rect_touches_water(Rect2i(1, 8, 2, 2)))
	assert_true(not g.rect_touches_water(Rect2i(2, 7, 2, 2)))

func test_duplicate_is_deep() -> void:
	var g := Grid.new(4, 4)
	var d := g.duplicate_grid()
	d.set_zone(1, 1, Defs.Zone.R)
	assert_eq(g.get_zone(1, 1), Defs.Zone.NONE)
