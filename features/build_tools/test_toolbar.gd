extends TestCase

const T := ToolController.Tool

func _rig() -> Array:
	var session: Node = load("res://app/game_session.gd").new()
	session.new_game(3, 32, 32)
	var tools := ToolController.new()
	tools.session = session
	var bar: Node = load("res://features/build_tools/toolbar.tscn").instantiate()
	bar.session = session
	bar.tools = tools
	bar._ready()
	return [bar, tools, session]

func _done(r: Array) -> void:
	r[0].free()
	r[1].free()
	r[2].free()

func _button(bar: Node, icon: String) -> ToolButton:
	for b: ToolButton in bar.buttons:
		if b.item["icon"] == icon:
			return b
	return null

func _items() -> Array:
	var out: Array = []
	for g in ToolbarData.groups():
		out.append_array(g["items"])
	return out

func test_every_tool_and_placeable_is_offered() -> void:
	var tools: Dictionary = {}
	var placed: Dictionary = {}
	for it in _items():
		tools[it["tool"]] = true
		if it["tool"] == T.PLACE:
			placed[it["btype"]] = true
	for t in [T.ROAD, T.ZONE_R, T.ZONE_C, T.ZONE_I, T.DEZONE, T.BULLDOZE, T.POWER_LINE, T.PLACE]:
		assert_true(tools.has(t), "tool %d" % t)
	for bt in Defs.BUILDING_COST:
		assert_true(placed.has(bt), "building %d" % bt)

func test_hotkey_labels_match_controller() -> void:
	for it in _items():
		if it["hotkey"] == "":
			continue
		var key: int = KEY_0 + int(it["hotkey"])
		assert_eq(ToolController.HOTKEYS[key][0], it["tool"], str(it["label"]))
		assert_eq(ToolController.HOTKEYS[key][1], it["btype"], str(it["label"]))

func test_tooltips() -> void:
	var road: Dictionary = _items()[0]
	assert_eq(ToolbarData.tooltip(road, false), "Road\n$10 per tile\nHotkey: 1")
	var police: Dictionary = _items().filter(func(i: Dictionary) -> bool: return i["icon"] == "police")[0]
	assert_eq(ToolbarData.tooltip(police, true), "Police station\nLocked: reach 100 population")

func test_click_selects_and_second_click_clears() -> void:
	var r := _rig()
	var b := _button(r[0], "road")
	b.pressed.emit()
	assert_eq(r[1].tool, T.ROAD)
	assert_true(b.button_pressed)
	b.pressed.emit()
	assert_eq(r[1].tool, T.NONE)
	assert_true(not b.button_pressed)
	_done(r)

func test_place_tool_carries_building_type() -> void:
	var r := _rig()
	_button(r[0], "plant").pressed.emit()
	assert_eq(r[1].tool, T.PLACE)
	assert_eq(r[1].btype, Defs.BType.POWER_PLANT)
	assert_true(not _button(r[0], "pump").button_pressed, "same tool, other building")
	_done(r)

func test_hotkey_choice_lights_the_button() -> void:
	var r := _rig()
	r[1].set_tool(T.BULLDOZE)
	assert_true(_button(r[0], "bulldoze").button_pressed)
	r[1].set_tool(T.NONE)
	assert_true(not _button(r[0], "bulldoze").button_pressed)
	_done(r)

func test_services_unlock_with_population() -> void:
	var r := _rig()
	var police := _button(r[0], "police")
	assert_true(police.disabled)
	assert_true(police.tooltip_text.contains("Locked"))
	assert_true(not _button(r[0], "plant").disabled)
	r[2].state.stats["population"] = 150
	Milestones.update(r[2].state)
	r[2].stats_changed.emit()
	assert_true(not police.disabled)
	assert_true(not police.tooltip_text.contains("Locked"))
	assert_true(_button(r[0], "school").disabled, "school needs 500")
	_done(r)
