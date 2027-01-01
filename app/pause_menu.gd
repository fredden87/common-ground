extends Control
## Esc menu. Stops the clock while open and puts it back on close.

signal opened
signal closed_menu
signal settings_requested
signal save_requested
signal load_requested
signal quit_requested

var session: Node = null  ## tests inject session and folder
var save_dir: String = SaveSystem.DEFAULT_DIR
var resume_speed: int = 0  ## the speed to go back to; saves record this one

func _ready() -> void:
	if session == null:
		session = GameSession
	%Resume.pressed.connect(close)
	%Save.pressed.connect(save_requested.emit)
	%Load.pressed.connect(load_requested.emit)
	%Settings.pressed.connect(settings_requested.emit)
	%Quit.pressed.connect(quit_requested.emit)
	visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()

func toggle() -> void:
	if visible:
		close()
	else:
		open()

func open() -> void:
	if not session.has_city():
		return
	resume_speed = session.state.speed
	if resume_speed != 0:
		session.submit({"type": Commands.SET_SPEED, "speed": 0})
	refresh_load()
	visible = true
	opened.emit()

func close() -> void:
	if not visible:
		return
	visible = false
	if resume_speed != 0:
		session.submit({"type": Commands.SET_SPEED, "speed": resume_speed})
	closed_menu.emit()

## A different city is running now: keep the speed it was saved with.
func close_after_load() -> void:
	resume_speed = 0
	close()

func refresh_load() -> void:
	(%Load as Button).disabled = SaveSystem.list_saves(save_dir).is_empty()
