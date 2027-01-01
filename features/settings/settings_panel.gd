extends Control
## Settings dialog, shared by the main menu and the pause menu. It edits the settings object
## and reports changes; applying and saving them is the owner's job.

signal changed
signal closed

const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]

var settings: GameSettings = null  ## set by open() or by tests
var _quality_buttons: Array[Button] = []

func _ready() -> void:
	(%Volume as HSlider).value_changed.connect(_on_volume)
	(%Scale as HSlider).min_value = UiScale.MIN_SCALE
	(%Scale as HSlider).max_value = UiScale.MAX_SCALE
	(%Scale as HSlider).step = 0.25
	(%Scale as HSlider).value_changed.connect(_on_scale)
	(%EdgeScroll as CheckButton).toggled.connect(_on_edge_scroll)
	%Back.pressed.connect(close)
	for i in QUALITY_NAMES.size():
		var b := Button.new()
		b.text = QUALITY_NAMES[i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_on_quality.bind(i))
		%Quality.add_child(b)
		_quality_buttons.append(b)
	visible = false

func open(target: GameSettings) -> void:
	settings = target
	visible = true
	_sync()

func close() -> void:
	visible = false
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _sync() -> void:
	(%Volume as HSlider).set_value_no_signal(settings.volume)
	(%Scale as HSlider).set_value_no_signal(settings.ui_scale)
	(%EdgeScroll as CheckButton).set_pressed_no_signal(settings.edge_scroll)
	%ScaleValue.text = "%d%%" % roundi(settings.ui_scale * 100.0)
	%VolumeValue.text = "%d%%" % roundi(settings.volume * 100.0)
	for i in _quality_buttons.size():
		_quality_buttons[i].set_pressed_no_signal(i == settings.quality)

func _after_edit() -> void:
	_sync()
	changed.emit()

func _on_volume(v: float) -> void:
	settings.set_volume(v)
	_after_edit()

func _on_scale(v: float) -> void:
	settings.set_ui_scale(v)
	_after_edit()

func _on_edge_scroll(on: bool) -> void:
	settings.edge_scroll = on
	_after_edit()

func _on_quality(q: int) -> void:
	settings.set_quality(q)
	_after_edit()
