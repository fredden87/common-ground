extends TestCase

func _theme() -> Theme:
	return load("res://core/theme.tres")

func test_theme_is_the_project_default() -> void:
	assert_eq(ProjectSettings.get_setting("gui/theme/custom"), "res://core/theme.tres")

func test_panels_are_rounded_with_a_shadow() -> void:
	var box := _theme().get_stylebox("panel", "PanelContainer") as StyleBoxFlat
	assert_true(box != null)
	assert_true(box.corner_radius_top_left > 0, "rounded")
	assert_true(box.shadow_size > 0, "shadow")

func test_button_states_are_distinct() -> void:
	var t := _theme()
	var seen: Dictionary = {}
	for state in ["normal", "hover", "pressed", "disabled"]:
		seen[(t.get_stylebox(state, "Button") as StyleBoxFlat).bg_color] = true
	assert_eq(seen.size(), 4)

func test_text_contrasts_with_panels() -> void:
	var t := _theme()
	var bg: Color = (t.get_stylebox("panel", "PanelContainer") as StyleBoxFlat).bg_color
	var text: Color = t.get_color("font_color", "Label")
	assert_true(text.get_luminance() - bg.get_luminance() > 0.5)

func test_ui_scale_is_clamped() -> void:
	assert_eq(UiScale.clamped(0.1), UiScale.MIN_SCALE)
	assert_eq(UiScale.clamped(9.0), UiScale.MAX_SCALE)
	assert_eq(UiScale.clamped(1.25), 1.25)
