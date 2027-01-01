extends TestCase

func _flat(size: int = 16) -> CityState:
	var s := CityState.new()
	s.grid = Grid.new(size, size)
	return s

func _road(ax: int, ay: int, bx: int, by: int, vf: bool = false) -> Dictionary:
	return {"type": Commands.ROAD_LINE, "player_id": 1, "ax": ax, "ay": ay, "bx": bx, "by": by, "vertical_first": vf}

func _doze(x: int, y: int, w: int, h: int) -> Dictionary:
	return {"type": Commands.BULLDOZE_RECT, "player_id": 1, "x": x, "y": y, "w": w, "h": h}

func test_line_path_straight_and_l() -> void:
	var p := CommandUtil.line_path(Vector2i(1, 1), Vector2i(4, 1))
	assert_eq(p.size(), 4)
	var l := CommandUtil.line_path(Vector2i(1, 1), Vector2i(3, 4))
	assert_eq(l.size(), 6)  # 3 horizontal + 3 more vertical, corner not duplicated
	assert_eq(l[2], Vector2i(3, 1), "horizontal first")
	var lv := CommandUtil.line_path(Vector2i(1, 1), Vector2i(3, 4), true)
	assert_eq(lv[3], Vector2i(1, 4), "vertical first")
	assert_eq(CommandUtil.line_path(Vector2i(2, 2), Vector2i(2, 2)).size(), 1)

func test_road_placement_and_cost() -> void:
	var s := _flat()
	var m := s.money
	assert_eq(Commands.try_apply(s, _road(0, 5, 9, 5)), "")
	assert_eq(s.money, m - 10 * Defs.COST_ROAD)
	assert_true(s.grid.is_road(9, 5))
	# overlapping road only pays for new tiles
	assert_eq(Commands.cost(s, _road(5, 5, 5, 8)), 3 * Defs.COST_ROAD)
	assert_eq(Commands.validate(s, _road(2, 5, 6, 5)), "Road already there")

func test_road_rejects_water_bounds_buildings() -> void:
	var s := _flat()
	s.grid.set_terrain(3, 3, Defs.Terrain.WATER)
	assert_eq(Commands.validate(s, _road(0, 3, 5, 3)), "Can't build roads on water")
	assert_eq(Commands.validate(s, _road(10, 10, 20, 10)), "Out of bounds")
	s.add_building(Defs.BType.RES, Rect2i(7, 7, 1, 1))
	assert_eq(Commands.validate(s, _road(7, 0, 7, 9)), "Blocked by a building")
	var before := s.grid.checksum()
	assert_true(Commands.try_apply(s, _road(0, 3, 5, 3)) != "")
	assert_eq(s.grid.checksum(), before, "rejected command changes nothing")

func test_road_insufficient_funds() -> void:
	var s := _flat()
	s.money = 25
	assert_true(Commands.validate(s, _road(0, 0, 5, 0)).begins_with("Not enough money"))
	assert_eq(Commands.validate(s, _road(0, 0, 1, 0)), "")

func test_road_clears_trees_and_zone() -> void:
	var s := _flat()
	s.grid.set_terrain(2, 0, Defs.Terrain.TREES)
	s.grid.set_zone(3, 0, Defs.Zone.R)
	var m := s.money
	var changed := Commands.apply(s, _road(0, 0, 4, 0))
	assert_eq(s.money, m - 5 * Defs.COST_ROAD - Defs.COST_TREE_CLEAR)
	assert_eq(s.grid.get_terrain(2, 0), Defs.Terrain.GRASS)
	assert_eq(s.grid.get_zone(3, 0), Defs.Zone.NONE)
	assert_true(changed.has_point(Vector2i(5, 1)), "dirty rect grown for neighbour masks")

func test_bulldoze_removes_everything_and_refunds_nothing() -> void:
	var s := _flat()
	Commands.apply(s, _road(0, 0, 5, 0))
	s.grid.set_terrain(8, 8, Defs.Terrain.TREES)
	s.grid.set_zone(1, 1, Defs.Zone.C)
	var bid := s.add_building(Defs.BType.POWER_PLANT, Rect2i(2, 2, 3, 3))
	var m := s.money
	# rect covers road tiles 0..3 of row 0, one corner of the plant, zone tile
	assert_eq(Commands.try_apply(s, _doze(0, 0, 3, 3)), "")
	assert_eq(s.money, m - (3 + 9) * Defs.COST_BULLDOZE, "3 road tiles + whole 3x3 plant")
	assert_true(not s.grid.is_road(2, 0))
	assert_true(s.grid.is_road(3, 0))
	assert_true(not s.buildings.has(bid))
	assert_eq(s.grid.get_building(4, 4), 0, "whole footprint cleared")
	assert_eq(s.grid.get_zone(1, 1), Defs.Zone.NONE)
	assert_true(s.money <= m, "never refunds")

func test_bulldoze_validation() -> void:
	var s := _flat()
	assert_eq(Commands.validate(s, _doze(0, 0, 4, 4)), "Nothing to bulldoze")
	assert_eq(Commands.validate(s, _doze(40, 40, 2, 2)), "Out of bounds")
	s.grid.set_terrain(1, 1, Defs.Terrain.TREES)
	s.money = 0
	assert_true(Commands.validate(s, _doze(0, 0, 4, 4)).begins_with("Not enough money"))
	s.money = 2
	assert_eq(Commands.try_apply(s, _doze(0, 0, 4, 4)), "")
	assert_eq(s.grid.get_terrain(1, 1), Defs.Terrain.GRASS)
	assert_eq(s.money, 0)

func test_unknown_command() -> void:
	assert_eq(Commands.validate(_flat(), {"type": "nope"}), "Unknown command")
