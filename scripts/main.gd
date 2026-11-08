extends Node3D
## Entry point: starts a city. The main menu (3.8) takes this over later.

const DEMO_CAMERA_DISTANCE: float = 240.0
const DEMO_FOCUS_SHIFT: float = 22.0
const DEMO_PITCH_DEGREES: float = 40.0

func _ready() -> void:
	if "--demo" in OS.get_cmdline_user_args():
		_start_demo()
	else:
		GameSession.new_game()
	print("[CommonGround] main ready")

func _start_demo() -> void:
	var result := DemoCity.build(GameSession)
	for failure: String in result["failures"]:
		push_warning("Demo: " + failure)
	$UI/Toasts.clear()  # the build's milestones shouldn't clutter the finished picture
	var area: Rect2i = result["area"]
	var centre := (Vector2(area.position) + Vector2(area.size) * 0.5) * Defs.TILE_SIZE
	var rig: CameraRig = $CameraRig
	rig.target_pitch = deg_to_rad(DEMO_PITCH_DEGREES)
	# Nudged towards the camera so the near corner of the grid stays in frame.
	var toward_camera := Vector3(sin(rig.target_yaw), 0.0, cos(rig.target_yaw)) * DEMO_FOCUS_SHIFT
	rig.snap_to(Vector3(centre.x, 0.0, centre.y) + toward_camera, DEMO_CAMERA_DISTANCE)
