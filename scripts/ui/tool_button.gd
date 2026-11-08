class_name ToolButton
extends Button
## A square toolbar button: drawn icon plus a small hotkey digit.

const SIZE: float = 50.0
const ICON_MARGIN: float = 11.0
const COL_ICON := Color(0.93, 0.91, 0.85)
const COL_ACTIVE := Color(1.0, 1.0, 1.0)
const COL_LOCKED := Color(0.5, 0.52, 0.56)
const ZONE_COLORS: Dictionary = {"zone_r": Color("7fe08c"), "zone_c": Color("78b2f2"), "zone_i": Color("f2cf60")}

var item: Dictionary = {}

func setup(entry: Dictionary) -> void:
	item = entry
	custom_minimum_size = Vector2(SIZE, SIZE)
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE

func _draw() -> void:
	var r := Rect2(Vector2.ONE * ICON_MARGIN, size - Vector2.ONE * ICON_MARGIN * 2.0)
	ToolIcons.draw(self, str(item.get("icon", "")), r, _icon_color())
	var key := str(item.get("hotkey", ""))
	if key != "" and not disabled:
		draw_string(get_theme_default_font(), Vector2(size.x - 11.0, 13.0), key,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.6))

func _icon_color() -> Color:
	if disabled:
		return COL_LOCKED
	if button_pressed:
		return COL_ACTIVE
	return ZONE_COLORS.get(item.get("icon", ""), COL_ICON)
