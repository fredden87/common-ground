extends TestCase
## Drives ToolController with real input events against a real session script.

const T := ToolController.Tool

func _rig() -> Array:
	var session: Node = load("res://scripts/game_session.gd").new()
	session.new_game(4, 48, 48)
	session.state.money = 1000000
	session.state.grid.terrain.fill(Defs.Terrain.GRASS)
	var c := ToolController.new()
	c.session = session
	return [c, session]

func _done(rig: Array) -> void:
	rig[0].free()
	rig[1].free()

func _key(c: ToolController, code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	c._unhandled_input(e)

func _button(c: ToolController, button: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = pressed
	c._unhandled_input(e)

func _drag(c: ToolController, a: Vector2i, b: Vector2i) -> void:
	c.set_hover(a)
	_button(c, MOUSE_BUTTON_LEFT, true)
	c.set_hover(b)
	_button(c, MOUSE_BUTTON_LEFT, false)

func test_hotkeys_select_tools() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	_key(c, KEY_1)
	assert_eq(c.tool, T.ROAD)
	_key(c, KEY_8)
	assert_eq(c.tool, T.PLACE)
	assert_eq(c.btype, Defs.BType.POWER_PLANT)
	_done(r)

func test_drag_road_submits_command() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	_key(c, KEY_1)
	_drag(c, Vector2i(2, 5), Vector2i(12, 5))
	assert_true(r[1].state.grid.is_road(12, 5))
	assert_true(not c.is_dragging())
	_done(r)

func test_zone_and_bulldoze_drag() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	var g: Grid = r[1].state.grid
	_key(c, KEY_1)
	_drag(c, Vector2i(0, 10), Vector2i(20, 10))
	_key(c, KEY_3)
	_drag(c, Vector2i(6, 8), Vector2i(3, 9))  # reversed corners
	assert_eq(g.get_zone(4, 8), Defs.Zone.C)
	_key(c, KEY_6)
	_drag(c, Vector2i(0, 10), Vector2i(1, 10))
	assert_true(not g.is_road(1, 10))
	assert_true(g.is_road(2, 10))
	_done(r)

func test_place_on_click_centres_footprint_and_stays_active() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	var s: CityState = r[1].state
	r[1].submit({"type": Commands.ROAD_LINE, "ax": 0, "ay": 10, "bx": 30, "by": 10})
	_key(c, KEY_8)
	c.set_hover(Vector2i(6, 8))  # 3×3 centred here spans rows 7..9, touching the road
	_button(c, MOUSE_BUTTON_LEFT, true)
	assert_eq(s.building_at(5, 7)["type"], Defs.BType.POWER_PLANT)
	assert_eq(c.tool, T.PLACE, "tool stays for repeated placing")
	_done(r)

func test_esc_cancels_drag_then_tool() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	# Run through cancel() directly: Esc's handler also needs a viewport (not in a tree).
	c.set_tool(T.ROAD)
	c.set_hover(Vector2i(1, 1))
	_button(c, MOUSE_BUTTON_LEFT, true)
	c.cancel()
	assert_true(not c.is_dragging())
	assert_eq(c.tool, T.ROAD, "first cancel only ends the drag")
	_button(c, MOUSE_BUTTON_LEFT, false)
	assert_true(not r[1].state.grid.is_road(1, 1), "cancelled drag builds nothing")
	c.cancel()
	assert_eq(c.tool, T.NONE)
	_done(r)

func test_rmb_tap_cancels_but_rmb_drag_does_not() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	c.set_tool(T.ROAD)
	_button(c, MOUSE_BUTTON_RIGHT, true)
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(50, 0)
	m.button_mask = MOUSE_BUTTON_MASK_RIGHT
	c._unhandled_input(m)
	_button(c, MOUSE_BUTTON_RIGHT, false)
	assert_eq(c.tool, T.ROAD, "that was a camera pan")
	_button(c, MOUSE_BUTTON_RIGHT, true)
	_button(c, MOUSE_BUTTON_RIGHT, false)
	assert_eq(c.tool, T.NONE)
	_done(r)

func test_leaving_map_keeps_last_end_and_no_tile_press_ignored() -> void:
	var r := _rig()
	var c: ToolController = r[0]
	c.set_tool(T.ROAD)
	c.set_hover(ToolController.NO_TILE)
	_button(c, MOUSE_BUTTON_LEFT, true)
	assert_true(not c.is_dragging(), "press off-map ignored")
	c.set_hover(Vector2i(1, 1))
	_button(c, MOUSE_BUTTON_LEFT, true)
	c.set_hover(Vector2i(5, 1))
	c.set_hover(ToolController.NO_TILE)
	assert_eq(c.drag_end, Vector2i(5, 1))
	_done(r)

func test_vertical_drag_goes_vertical_first() -> void:
	var cmd := ToolController.command_for(T.ROAD, 0, Vector2i(0, 0), Vector2i(1, 9))
	assert_true(cmd["vertical_first"])
	assert_true(not ToolController.command_for(T.ROAD, 0, Vector2i(0, 0), Vector2i(9, 1))["vertical_first"])

func test_placement_origin() -> void:
	assert_eq(ToolController.placement_origin(Vector2i(10, 10), Defs.BType.POWER_PLANT), Vector2i(9, 9))
	assert_eq(ToolController.placement_origin(Vector2i(10, 10), Defs.BType.PARK), Vector2i(10, 10))
