extends Node3D
## Entry point. Normally opens the menu over a demo city; `--demo` jumps straight to that
## city in-game and `--newgame` straight to an empty one.

const SAVE_LOAD_SAVE: int = 0  ## SaveLoadPanel.Mode.SAVE; that scene has no class_name
const SAVE_LOAD_LOAD: int = 1
const DEMO_CAMERA_DISTANCE: float = 240.0
const DEMO_FOCUS_SHIFT: float = 22.0
const DEMO_PITCH_DEGREES: float = 40.0
const MENU_TICKS: int = 200          ## quicker than the full demo: this delays every launch
const MENU_CAMERA_DISTANCE: float = 215.0
const MENU_PITCH_DEGREES: float = 27.0
const MENU_ORBIT_SPEED: float = 0.05 ## radians per second

var _in_menu: bool = false

## Everything that plays the game; off while the menu is up.
func _gameplay_nodes() -> Array[Node]:
	return [$ToolController, $UI/Hud, $UI/Toolbar, $UI/OverlayBar, $UI/BudgetPanel, $UI/InfoPanel, $UI/Toasts, $UI/PauseMenu]

func _wire_menus() -> void:
	var pause: Node = $UI/PauseMenu
	pause.opened.connect(_set_controls_enabled.bind(false))
	pause.closed_menu.connect(_set_controls_enabled.bind(true))
	pause.settings_requested.connect(_open_settings)
	pause.quit_requested.connect(_quit_to_menu)
	$UI/MainMenu.settings_requested.connect(_open_settings)
	$UI/MainMenu.load_requested.connect(_open_save_load.bind(SAVE_LOAD_LOAD))
	pause.save_requested.connect(_open_save_load.bind(SAVE_LOAD_SAVE))
	pause.load_requested.connect(_open_save_load.bind(SAVE_LOAD_LOAD))
	var saves: Node = $UI/SaveLoadPanel
	saves.closed.connect(_on_dialog_closed)
	saves.saved.connect(_on_saved)
	saves.loaded.connect(_on_loaded)
	$UI/Hud.budget_pressed.connect($UI/BudgetPanel.toggle)
	$UI/SettingsPanel.changed.connect(_apply_settings)
	$UI/SettingsPanel.closed.connect(_on_settings_closed)

func _open_settings() -> void:
	_cover_pause_menu()
	$UI/SettingsPanel.open(GameSession.settings)

func _on_settings_closed() -> void:
	GameSession.settings.save()
	_on_dialog_closed()

## While a dialog is over it, the pause menu mustn't catch Esc or show through the panel.
func _cover_pause_menu() -> void:
	$UI/PauseMenu.process_mode = Node.PROCESS_MODE_DISABLED
	$UI/PauseMenu.modulate.a = 0.0

func _on_dialog_closed() -> void:
	$UI/PauseMenu.modulate.a = 1.0
	$UI/PauseMenu.process_mode = Node.PROCESS_MODE_DISABLED if _in_menu else Node.PROCESS_MODE_INHERIT
	if not _in_menu:
		$UI/PauseMenu.refresh_load()

func _open_save_load(mode: int) -> void:
	_cover_pause_menu()
	var record: int = $UI/PauseMenu.resume_speed if mode == SAVE_LOAD_SAVE else -1
	$UI/SaveLoadPanel.open(mode, record)

func _on_saved(save_name: String) -> void:
	$UI/Toasts._push(Notifier.toast("Saved \"%s\"." % save_name, Notifier.Kind.INFO))

func _on_loaded() -> void:
	if _in_menu:
		_leave_menu()
	else:
		_on_dialog_closed()
		$UI/PauseMenu.close_after_load()
	_frame_whole_map()

func _apply_settings() -> void:
	var s: GameSettings = GameSession.settings
	UiScale.apply(get_window(), s.ui_scale)
	($CameraRig as CameraRig).edge_scroll = s.edge_scroll
	GameSettings.apply_quality(s.quality, ($WorldEnvironment as WorldEnvironment).environment, $Sun)
	($WorldLook as WorldLook).dof_allowed = GameSettings.features(s.quality)["dof"]
	AudioServer.set_bus_volume_db(0, linear_to_db(s.volume))

## Input for the world and HUD stops while the pause menu is up; the world still draws.
func _set_controls_enabled(on: bool) -> void:
	var mode := Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for n: Node in [$ToolController, $UI/Hud, $UI/Toolbar, $UI/OverlayBar, $UI/BudgetPanel, $UI/InfoPanel]:
		n.process_mode = mode
	($CameraRig as CameraRig).locked = not on

## Reloading the scene is the whole reset: it reopens the menu with fresh nodes.
func _quit_to_menu() -> void:
	get_tree().reload_current_scene.call_deferred()

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	($UI/MainMenu as Control).visible = false
	_wire_menus()
	_apply_settings()
	if "--demo" in args:
		_start_demo()
	elif "--newgame" in args:
		GameSession.new_game()
	else:
		_open_menu()
	print("[CommonGround] main ready")

func _start_demo() -> void:
	var rig: CameraRig = $CameraRig
	var area := _build_demo(DemoCity.DEFAULT_TICKS)
	rig.target_pitch = deg_to_rad(DEMO_PITCH_DEGREES)
	# Nudged towards the camera so the near corner of the grid stays in frame.
	var toward_camera := Vector3(sin(rig.target_yaw), 0.0, cos(rig.target_yaw)) * DEMO_FOCUS_SHIFT
	var distance: float = DEMO_CAMERA_DISTANCE
	for a in OS.get_cmdline_user_args():  # lets screenshots check a chosen zoom
		if a.begins_with("--camera-distance="):
			distance = float(a.substr(18))
	rig.snap_to(_centre_of(area) + toward_camera, distance)

func _build_demo(ticks: int) -> Rect2i:
	($BuildingView as BuildingView).animate = false  # the demo appears already built
	var result := DemoCity.build(GameSession, ticks)
	($BuildingView as BuildingView).animate = true
	for failure: String in result["failures"]:
		push_warning("Demo: " + failure)
	$UI/Toasts.clear()  # the build's milestones shouldn't clutter the finished picture
	return result["area"]

func _centre_of(area: Rect2i) -> Vector3:
	var c := (Vector2(area.position) + Vector2(area.size) * 0.5) * Defs.TILE_SIZE
	return Vector3(c.x, 0.0, c.y)

func _open_menu() -> void:
	var area := _build_demo(MENU_TICKS)
	GameSession.state.speed = 0
	($TrafficView as TrafficView).keep_moving = true  # the menu backdrop stays alive
	var rig: CameraRig = $CameraRig
	rig.locked = true
	rig.target_pitch = deg_to_rad(MENU_PITCH_DEGREES)
	rig.snap_to(_centre_of(area), MENU_CAMERA_DISTANCE)
	var menu: Node = $UI/MainMenu
	menu.visible = true
	menu.host_requested.connect(_on_host)
	menu.quit_requested.connect(get_tree().quit)
	for n in _gameplay_nodes():
		n.process_mode = Node.PROCESS_MODE_DISABLED
		if n is CanvasItem:
			n.visible = false
	_in_menu = true

func _on_host() -> void:
	_leave_menu()
	GameSession.new_game()
	_frame_whole_map()

func _leave_menu() -> void:
	GameSession.profile.save()
	_in_menu = false
	($TrafficView as TrafficView).keep_moving = false
	$UI/MainMenu.visible = false
	for n in _gameplay_nodes():
		n.process_mode = Node.PROCESS_MODE_INHERIT
	for n: CanvasItem in [$UI/Hud, $UI/Toolbar, $UI/OverlayBar, $UI/Toasts]:
		n.visible = true
	($CameraRig as CameraRig).locked = false

func _frame_whole_map() -> void:
	var rig: CameraRig = $CameraRig
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	rig.target_pitch = deg_to_rad(DEMO_PITCH_DEGREES)
	rig.snap_to(Vector3(world * 0.5, 0.0, world * 0.5), CameraRig.START_DISTANCE)

func _process(delta: float) -> void:
	if _in_menu:
		($CameraRig as CameraRig).orbit(MENU_ORBIT_SPEED * delta, 0.0)
