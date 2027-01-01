extends PanelContainer
## Bottom-right list of map overlays, with a one-line key for the active one.

const M := OverlayData.Mode
const ENTRIES: Array = [
	[M.POWER, "Power"], [M.WATER, "Water"], [M.HAPPINESS, "Happiness"],
	[M.LAND_VALUE, "Land value"], [M.POLLUTION, "Pollution"], [M.COVERAGE, "Services"],
]

var overlay: OverlayView = null  ## tests inject their own
var buttons: Dictionary = {}     ## mode -> Button

func _ready() -> void:
	if overlay == null:
		overlay = get_node("../../OverlayView")
	var grid: GridContainer = %Buttons
	for entry: Array in ENTRIES:
		var b := Button.new()
		b.text = entry[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_pressed.bind(entry[0]))
		grid.add_child(b)
		buttons[entry[0]] = b
	overlay.mode_changed.connect(_sync.unbind(1))
	_sync()

func _on_pressed(mode: int) -> void:
	overlay.toggle(mode)
	_sync()

func _sync() -> void:
	for mode: int in buttons:
		(buttons[mode] as Button).set_pressed_no_signal(mode == overlay.mode)
	var key := OverlayData.legend(overlay.mode)
	%Legend.text = key
	%Legend.visible = key != ""
	reset_size()
	position.y = get_parent_area_size().y - size.y - BOTTOM_MARGIN

const BOTTOM_MARGIN: float = 12.0
