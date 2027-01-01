extends TestCase
## Connections between the HUD and the features, which only main makes.

func test_hud_budget_button_opens_the_budget_panel() -> void:
	var main: Node = load("res://app/main.tscn").instantiate()
	main._wire_menus()
	var panel: Control = main.get_node("UI/BudgetPanel")
	panel.session = load("res://app/game_session.gd").new()
	panel.visible = false
	main.get_node("UI/Hud").budget_pressed.emit()
	assert_true(panel.visible, "opens")
	main.get_node("UI/Hud").budget_pressed.emit()
	assert_true(not panel.visible, "closes")
	panel.session.free()
	main.free()
