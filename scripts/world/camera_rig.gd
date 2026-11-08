class_name CameraRig
extends Node3D
## Orbit/pan/zoom camera. The rig sits at the focus point; the child Camera3D orbits it.
## Keys: WASD/arrows pan, Q/E rotate. Mouse: MMB drag orbit, RMB drag pan, wheel zoom.

const PITCH_MIN: float = deg_to_rad(20.0)
const PITCH_MAX: float = deg_to_rad(82.0)
const DISTANCE_MIN: float = 24.0
const START_DISTANCE: float = 240.0
const DISTANCE_MAX: float = 460.0
const ZOOM_STEP: float = 1.12
const KEY_PAN_SPEED: float = 0.9      ## fraction of camera distance per second
const KEY_ROTATE_SPEED: float = 1.6   ## radians per second
const MOUSE_ORBIT_SPEED: float = 0.006
const SMOOTHING: float = 12.0
const EDGE_MARGIN: float = 12.0
const DRAG_THRESHOLD: float = 4.0     ## pixels before RMB counts as a pan, not a click

@export var edge_scroll: bool = false

var locked: bool = false  ## ignores the player, e.g. behind the main menu

var target_focus: Vector3 = Vector3.ZERO
var target_yaw: float = deg_to_rad(35.0)
var target_pitch: float = deg_to_rad(48.0)
var target_distance: float = START_DISTANCE
var map_size_world: float = Defs.MAP_SIZE * Defs.TILE_SIZE

var _yaw: float = target_yaw
var _pitch: float = target_pitch
var _distance: float = target_distance
var _rmb_travel: float = 0.0
@onready var _camera: Camera3D = $Camera3D

func _ready() -> void:
	target_focus = Vector3(map_size_world * 0.5, 0.0, map_size_world * 0.5)
	position = target_focus
	_apply_transform()

## Instantly centre on a world position (no smoothing).
func snap_to(focus: Vector3, distance: float = target_distance) -> void:
	target_focus = clamp_focus(focus)
	target_distance = clampf(distance, DISTANCE_MIN, DISTANCE_MAX)
	position = target_focus
	_yaw = target_yaw
	_pitch = target_pitch
	_distance = target_distance
	_apply_transform()

func clamp_focus(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, 0.0, map_size_world), 0.0, clampf(p.z, 0.0, map_size_world))

## World-space movement for a screen-relative pan (x right, y forward), honouring yaw.
func pan_vector(input: Vector2) -> Vector3:
	var right := Vector3(cos(target_yaw), 0.0, -sin(target_yaw))
	var forward := Vector3(-sin(target_yaw), 0.0, -cos(target_yaw))
	return right * input.x + forward * input.y

func pan(input: Vector2) -> void:
	target_focus = clamp_focus(target_focus + pan_vector(input))

func zoom(steps: float) -> void:
	target_distance = clampf(target_distance * pow(ZOOM_STEP, steps), DISTANCE_MIN, DISTANCE_MAX)

func orbit(yaw_delta: float, pitch_delta: float) -> void:
	target_yaw = wrapf(target_yaw + yaw_delta, -PI, PI)
	# Keep the smoothed yaw on the same side of the wrap so it never spins the long way.
	_yaw = target_yaw - wrapf(target_yaw - _yaw, -PI, PI)
	target_pitch = clampf(target_pitch + pitch_delta, PITCH_MIN, PITCH_MAX)

func _unhandled_input(event: InputEvent) -> void:
	if locked:
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom(-1.0)
			MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0)
			MOUSE_BUTTON_RIGHT: _rmb_travel = 0.0
	elif event is InputEventMouseMotion:
		if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
			orbit(-event.relative.x * MOUSE_ORBIT_SPEED, event.relative.y * MOUSE_ORBIT_SPEED)
		elif event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			_rmb_travel += event.relative.length()
			if _rmb_travel > DRAG_THRESHOLD:
				pan(_mouse_pan(event.relative))

## Pixels → world units so the ground roughly follows the cursor at any zoom.
func _mouse_pan(rel: Vector2) -> Vector2:
	var h: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
	var fov: float = _camera.fov if _camera != null else 40.0
	var per_pixel: float = 2.0 * target_distance * tan(deg_to_rad(fov) * 0.5) / h
	return Vector2(-rel.x, rel.y) * per_pixel

func _keyboard_axes() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT): v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT): v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN): v.y -= 1.0
	return v

func _edge_axes() -> Vector2:
	if not edge_scroll:
		return Vector2.ZERO
	var vp := get_viewport()
	var m := vp.get_mouse_position()
	var size := vp.get_visible_rect().size
	var v := Vector2.ZERO
	if m.x < EDGE_MARGIN: v.x -= 1.0
	elif m.x > size.x - EDGE_MARGIN: v.x += 1.0
	if m.y < EDGE_MARGIN: v.y += 1.0
	elif m.y > size.y - EDGE_MARGIN: v.y -= 1.0
	return v

func _process(delta: float) -> void:
	if not locked:
		_player_movement(delta)
	step_smoothing(delta)

func _player_movement(delta: float) -> void:
	var axes := _keyboard_axes() + _edge_axes()
	if axes != Vector2.ZERO:
		pan(axes.limit_length(1.0) * KEY_PAN_SPEED * target_distance * delta)
	if Input.is_physical_key_pressed(KEY_Q):
		orbit(-KEY_ROTATE_SPEED * delta, 0.0)
	if Input.is_physical_key_pressed(KEY_E):
		orbit(KEY_ROTATE_SPEED * delta, 0.0)

## Ease the actual camera toward the targets (frame-rate independent).
func step_smoothing(delta: float) -> void:
	var t: float = 1.0 - exp(-SMOOTHING * delta)
	position = position.lerp(target_focus, t)
	_yaw = lerpf(_yaw, target_yaw, t)
	_pitch = lerpf(_pitch, target_pitch, t)
	_distance = lerpf(_distance, target_distance, t)
	_apply_transform()

## The smoothed distance actually in use this frame (shadows and detail follow it).
func current_distance() -> float:
	return _distance

func camera_offset() -> Vector3:
	return Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _distance

func _apply_transform() -> void:
	if _camera == null:
		return
	_camera.position = camera_offset()
	_camera.look_at(global_position if is_inside_tree() else position, Vector3.UP)
