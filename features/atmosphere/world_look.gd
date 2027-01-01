class_name WorldLook
extends Node
## Runs the sky: advances time of day, poses the sun, tints the environment, fits shadows
## and depth of field to the zoom, and tells the world when it's night or zoomed far out.
## Nodes in NIGHT_LISTENERS get set_night(amount), those in FAR_LISTENERS set_far_view(on).

const NIGHT_LISTENERS: StringName = &"night_listeners"
const FAR_LISTENERS: StringName = &"far_view_listeners"
const REFRESH_SECONDS: float = 0.5
const NIGHT_EPSILON: float = 0.004

const SHADOW_DISTANCE_FACTOR: float = 2.3
const SHADOW_DISTANCE_MIN: float = 90.0
const SHADOW_DISTANCE_MAX: float = 900.0
const FAR_VIEW_ENTER: float = 320.0     ## simple meshes beyond this camera distance
const FAR_VIEW_LEAVE: float = 290.0
const DOF_START: float = 150.0          ## depth of field fades in closer than this
const DOF_FULL: float = 55.0
const DOF_MAX_AMOUNT: float = 0.075

var time_of_day: float = DayCycle.START_TIME
var frozen: bool = false                ## held still by --time=x, for screenshots
var dof_allowed: bool = true

var _env: Environment
var _sun: DirectionalLight3D
var _rig: CameraRig
var _camera: Camera3D
var _sky: ProceduralSkyMaterial
var _attributes := CameraAttributesPractical.new()
var _since_refresh: float = REFRESH_SECONDS
var _night: float = -1.0
var _far_view: bool = false

func _ready() -> void:
	var main: Node = get_parent()
	_env = (main.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sun = main.get_node("Sun")
	_rig = main.get_node("CameraRig")
	_camera = main.get_node("CameraRig/Camera3D")
	_sky = _env.sky.sky_material as ProceduralSkyMaterial
	_env.adjustment_color_correction = ColorGrade.texture()
	_camera.attributes = _attributes
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--time="):
			time_of_day = float(a.substr(7))
			frozen = true
	_apply_time()

func _process(delta: float) -> void:
	if not frozen:
		time_of_day = fposmod(time_of_day + delta / DayCycle.SECONDS_PER_DAY, 1.0)
	_since_refresh += delta
	if _since_refresh >= REFRESH_SECONDS:  # the sky's radiance map is costly to redraw
		_since_refresh = 0.0
		_apply_time()
	_fit_to_camera()

func _apply_time() -> void:
	var s := DayCycle.sample(time_of_day)
	_sun.global_transform.basis = Basis.looking_at(-(s["to_light"] as Vector3), Vector3.UP)
	_sun.light_color = s["sun"]
	_sun.light_energy = s["energy"]
	_env.ambient_light_color = s["amb"]
	_env.ambient_light_energy = s["amb_e"]
	_env.fog_light_color = s["fog"]
	_sky.sky_top_color = s["top"]
	_sky.sky_horizon_color = s["hor"]
	_sky.ground_horizon_color = s["hor"]
	_sky.ground_bottom_color = (s["top"] as Color).lerp(Color(0.2, 0.22, 0.16), 0.6)
	var night: float = s["night"]
	if absf(night - _night) > NIGHT_EPSILON:
		_night = night
		BuildingFactory.glass_material().set_shader_parameter("night_amount", night)
		get_tree().call_group(NIGHT_LISTENERS, "set_night", night)

func _fit_to_camera() -> void:
	var distance: float = _rig.current_distance()
	var shadow_range: float = shadow_distance_for(distance)
	if absf(shadow_range - _sun.directional_shadow_max_distance) > 8.0:
		_sun.directional_shadow_max_distance = shadow_range
	var far: bool = far_view_after(_far_view, distance)
	if far != _far_view:
		_far_view = far
		get_tree().call_group(FAR_LISTENERS, "set_far_view", far)
	_fit_depth_of_field(distance)

func _fit_depth_of_field(distance: float) -> void:
	var amount: float = dof_amount_for(distance) if dof_allowed else 0.0
	var on: bool = amount > 0.002
	_attributes.dof_blur_far_enabled = on
	_attributes.dof_blur_near_enabled = on
	if on:  # a shallow band around the focus reads as a tilt-shift miniature
		_attributes.dof_blur_amount = amount
		_attributes.dof_blur_far_distance = distance * 1.22
		_attributes.dof_blur_far_transition = distance * 0.75
		_attributes.dof_blur_near_distance = distance * 0.5
		_attributes.dof_blur_near_transition = distance * 0.3

# --- Pure rules (unit-tested) -----------------------------------------------------------
static func shadow_distance_for(camera_distance: float) -> float:
	return clampf(camera_distance * SHADOW_DISTANCE_FACTOR, SHADOW_DISTANCE_MIN, SHADOW_DISTANCE_MAX)

## With hysteresis, so hovering at the threshold doesn't swap meshes back and forth.
static func far_view_after(current: bool, camera_distance: float) -> bool:
	return camera_distance > (FAR_VIEW_LEAVE if current else FAR_VIEW_ENTER)

static func dof_amount_for(camera_distance: float) -> float:
	return DOF_MAX_AMOUNT * (1.0 - smoothstep(DOF_FULL, DOF_START, camera_distance))
