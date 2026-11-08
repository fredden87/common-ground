extends Control
## The save slots dialog. In SAVE mode you type or pick a name; in LOAD mode you pick a city.
## Deleting takes two presses, and saving over a slot is labelled "Overwrite".

signal closed
signal saved(save_name: String)
signal loaded

enum Mode { SAVE, LOAD }

const HudScript := preload("res://scripts/ui/hud.gd")
const DELETE_TEXT := "Delete"
const DELETE_CONFIRM := "Sure?"
const DEFAULT_NAME := "My City"

var session: Node = null  ## tests inject session and folder
var save_dir: String = SaveSystem.DEFAULT_DIR
var mode: int = Mode.LOAD
var slot_buttons: Array[Button] = []
var delete_buttons: Array[Button] = []
var _speed_to_record: int = -1

func _ready() -> void:
	if session == null:
		session = GameSession
	(%NameEdit as LineEdit).text_changed.connect(_on_name_changed.unbind(1))
	(%NameEdit as LineEdit).text_submitted.connect(_on_submitted.unbind(1))
	%SaveButton.pressed.connect(save_now)
	%Back.pressed.connect(close)
	visible = false

## speed_to_record: the speed to store in the save, for saving while the pause menu holds
## the clock at 0. −1 records the current speed.
func open(new_mode: int, speed_to_record: int = -1) -> void:
	mode = new_mode
	_speed_to_record = speed_to_record
	%Title.text = "Save City" if mode == Mode.SAVE else "Load City"
	%SaveRow.visible = mode == Mode.SAVE
	(%NameEdit as LineEdit).text = DEFAULT_NAME
	%Status.text = ""
	visible = true
	_rebuild()

func close() -> void:
	visible = false
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _on_submitted() -> void:
	save_now()

func _on_name_changed() -> void:
	var save_name := (%NameEdit as LineEdit).text
	var button := %SaveButton as Button
	button.disabled = save_name.strip_edges().is_empty()
	button.text = "Overwrite" if FileAccess.file_exists(SaveSystem.path_for(save_name, save_dir)) else "Save"

func save_now() -> void:
	var save_name := (%NameEdit as LineEdit).text
	if save_name.strip_edges().is_empty():
		return
	var state: CityState = session.state
	var running: int = state.speed
	if _speed_to_record >= 0:
		state.speed = _speed_to_record
	var err: String = session.save_game(save_name, save_dir)
	state.speed = running
	if err != "":
		%Status.text = err
		return
	saved.emit(save_name)
	close()

func load_slot(save_name: String) -> void:
	var err: String = session.load_game(save_name, save_dir)
	if err != "":
		%Status.text = err
		return
	visible = false
	loaded.emit()

func _on_slot_pressed(save_name: String) -> void:
	if mode == Mode.LOAD:
		load_slot(save_name)
	else:
		(%NameEdit as LineEdit).text = save_name
		_on_name_changed()

## First press arms the button, the second deletes.
func _on_delete_pressed(button: Button, save_name: String) -> void:
	if button.text != DELETE_CONFIRM:
		button.text = DELETE_CONFIRM
		return
	SaveSystem.delete_save(save_name, save_dir)
	_rebuild.call_deferred()  # rebuilding frees this button, which is still emitting `pressed`

static func describe(entry: Dictionary) -> String:
	return "%s\n%s · Pop %s" % [entry["name"], HudScript.format_day(int(entry["day"])),
		HudScript.format_number(int(entry["population"]))]

func _rebuild() -> void:
	var list: VBoxContainer = %Slots
	for child in list.get_children():
		list.remove_child(child)
		child.free()
	slot_buttons.clear()
	delete_buttons.clear()
	var saves := SaveSystem.list_saves(save_dir)
	%Empty.visible = saves.is_empty()
	for entry: Dictionary in saves:
		list.add_child(_make_row(entry))
	_on_name_changed()

func _make_row(entry: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var slot := Button.new()
	slot.text = describe(entry)
	slot.alignment = HORIZONTAL_ALIGNMENT_LEFT
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.focus_mode = Control.FOCUS_NONE
	slot.pressed.connect(_on_slot_pressed.bind(str(entry["name"])))
	row.add_child(slot)
	slot_buttons.append(slot)
	var del := Button.new()
	del.text = DELETE_TEXT
	del.custom_minimum_size = Vector2(76, 0)
	del.focus_mode = Control.FOCUS_NONE
	del.pressed.connect(_on_delete_pressed.bind(del, str(entry["name"])))
	row.add_child(del)
	delete_buttons.append(del)
	return row
