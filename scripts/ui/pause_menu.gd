extends Control
## Esc menu. Stops the clock while open and puts it back on close.

signal opened
signal closed_menu
signal settings_requested
signal quit_requested

const QUICKSAVE := "quicksave"

var session: Node = null  ## tests inject session and folder
var save_dir: String = SaveSystem.DEFAULT_DIR
var _resume_speed: int = 0

func _ready() -> void:
	if session == null:
		session = GameSession
	%Resume.pressed.connect(close)
	%Save.pressed.connect(save)
	%Load.pressed.connect(load_city)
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
	_resume_speed = session.state.speed
	if _resume_speed != 0:
		session.submit({"type": Commands.SET_SPEED, "speed": 0})
	%Status.text = ""
	_refresh_load()
	visible = true
	opened.emit()

func close() -> void:
	if not visible:
		return
	visible = false
	if _resume_speed != 0:
		session.submit({"type": Commands.SET_SPEED, "speed": _resume_speed})
	closed_menu.emit()

func save() -> void:
	# Written with the clock running, so loading doesn't leave the city paused.
	var state: CityState = session.state
	var paused_speed: int = state.speed
	state.speed = _resume_speed
	var err: String = session.save_game(QUICKSAVE, save_dir)
	state.speed = paused_speed
	%Status.text = "City saved." if err == "" else err
	_refresh_load()

func load_city() -> void:
	var err: String = session.load_game(QUICKSAVE, save_dir)
	if err != "":
		%Status.text = err
		return
	_resume_speed = 0  # keep whatever speed the save recorded
	close()

func _refresh_load() -> void:
	(%Load as Button).disabled = not FileAccess.file_exists(SaveSystem.path_for(QUICKSAVE, save_dir))
