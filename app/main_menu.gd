extends Control
## Title screen over the live demo city. Join stays disabled until task 4.10 wires it up.

signal host_requested
signal quit_requested
signal settings_requested
signal load_requested

const SWATCH: float = 34.0
const COL_SELECTED := Color(1, 1, 1, 0.95)

var session: Node = null  ## tests inject session and folder
var save_dir: String = SaveSystem.DEFAULT_DIR
var swatches: Array[Button] = []

func _ready() -> void:
	if session == null:
		session = GameSession
	var row: HBoxContainer = %Colors
	for i in Defs.PLAYER_COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(SWATCH, SWATCH)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(select_color.bind(i))
		row.add_child(b)
		swatches.append(b)
	var name_edit: LineEdit = %NameEdit
	name_edit.max_length = PlayerProfile.MAX_NAME_LENGTH
	name_edit.text = session.profile.display_name
	name_edit.text_changed.connect(_on_name_changed)
	%Host.pressed.connect(host_requested.emit)
	%Quit.pressed.connect(quit_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Load.pressed.connect(load_requested.emit)
	refresh_load()
	_style_swatches()

func refresh_load() -> void:
	var none: bool = SaveSystem.list_saves(save_dir).is_empty()
	(%Load as Button).disabled = none
	(%Load as Button).tooltip_text = "No saved cities yet" if none else ""

func _on_name_changed(value: String) -> void:
	session.profile.set_display_name(value)

func select_color(index: int) -> void:
	session.profile.set_color_index(index)
	_style_swatches()

func _style_swatches() -> void:
	for i in swatches.size():
		var selected: bool = i == session.profile.color_index
		var box := StyleBoxFlat.new()
		box.bg_color = Defs.PLAYER_COLORS[i]
		box.set_corner_radius_all(int(SWATCH * 0.5))
		box.set_border_width_all(3 if selected else 0)
		box.border_color = COL_SELECTED
		for state in ["normal", "hover", "pressed"]:
			swatches[i].add_theme_stylebox_override(state, box)
