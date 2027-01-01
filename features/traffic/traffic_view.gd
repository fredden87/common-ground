class_name TrafficView
extends Node3D
## Draws cars, trucks and pedestrians. Numbers follow the population; movement stops with
## the simulation's pause, and pedestrians (too small to see) hide in the far view.

const MAX_CARS: int = 260
const MAX_WALKERS: int = 220
const CAR_LANE: float = 0.7
const CAR_SPEED: float = 7.0
const CAR_Y: float = 0.06
const WALK_LANE: float = 1.68
const WALK_SPEED: float = 1.3
const WALK_Y: float = 0.16
const TRUCK_EVERY: int = 6
const SYNC_SECONDS: float = 2.0

const PAINTS: Array[Color] = [Color("c23b32"), Color("2f6aa6"), Color("e6e1d6"), Color("23272e"), Color("d9a53a"), Color("5c8a6d"), Color("8a8f98"), Color("7a4a8c")]
const SHIRTS: Array[Color] = [Color("c9543f"), Color("3f76b0"), Color("e0c15a"), Color("5f9a70"), Color("d7d2c8"), Color("8a5aa0")]

var keep_moving: bool = false         ## set behind the menu, where the sim is paused
var cars := TrafficModel.new(CAR_LANE, CAR_SPEED, CAR_Y, 4001)
var walkers := TrafficModel.new(WALK_LANE, WALK_SPEED, WALK_Y, 4002)
var _car_mesh: MultiMesh
var _truck_mesh: MultiMesh
var _walker_mesh: MultiMesh
var _walker_node: MultiMeshInstance3D
var _material: ShaderMaterial
var _dirty: bool = false
var _since_sync: float = 0.0

func _ready() -> void:
	add_to_group(ViewGroups.NIGHT_LISTENERS)
	add_to_group(ViewGroups.FAR_LISTENERS)
	_material = ShaderMaterial.new()
	_material.shader = load("res://features/traffic/vehicle.gdshader")
	_car_mesh = _multimesh(VehicleMeshes.car(), MAX_CARS).multimesh
	_truck_mesh = _multimesh(VehicleMeshes.truck(), MAX_CARS).multimesh
	_walker_node = _multimesh(VehicleMeshes.walker(), MAX_WALKERS)
	_walker_mesh = _walker_node.multimesh
	GameSession.city_changed.connect(_sync)
	GameSession.tiles_changed.connect(func(_r: Rect2i) -> void: _dirty = true)

func _multimesh(mesh: ArrayMesh, count: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	mm.custom_aabb = AABB(Vector3.ZERO, Vector3(world, 6.0, world))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = _material
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(inst)
	return inst

func set_night(amount: float) -> void:
	_material.set_shader_parameter("night_amount", amount)

func set_far_view(on: bool) -> void:
	_walker_node.visible = not on

func _sync() -> void:
	var state: CityState = GameSession.state
	var roads: int = road_count(state.grid)
	var population: int = int(state.stats.get("population", 0))
	cars.sync(state.grid, car_target(roads, population))
	walkers.sync(state.grid, walker_target(roads, population))

func _process(delta: float) -> void:
	var state: CityState = GameSession.state
	if state == null:
		return
	_since_sync += delta
	if _since_sync >= SYNC_SECONDS or (_dirty and _since_sync >= 0.3):
		_since_sync = 0.0
		_dirty = false
		_sync()
	if state.speed > 0 or keep_moving:
		cars.step(delta)
		walkers.step(delta)
	_draw_all()

func _draw_all() -> void:
	var c: int = 0
	var t: int = 0
	for a in cars.agents:
		var xform: Transform3D = cars.pose_of(a)
		var paint: Color = PAINTS[a.look % PAINTS.size()]
		if a.look % TRUCK_EVERY == 0:
			_truck_mesh.set_instance_transform(t, xform)
			_truck_mesh.set_instance_color(t, Color.WHITE)
			t += 1
		else:
			_car_mesh.set_instance_transform(c, xform)
			_car_mesh.set_instance_color(c, paint)
			c += 1
	_car_mesh.visible_instance_count = c
	_truck_mesh.visible_instance_count = t
	var w: int = 0
	if _walker_node.visible:
		for a in walkers.agents:
			_walker_mesh.set_instance_transform(w, walkers.pose_of(a))
			_walker_mesh.set_instance_color(w, SHIRTS[a.look % SHIRTS.size()])
			w += 1
	_walker_mesh.visible_instance_count = w

# --- Pure rules (unit-tested) -----------------------------------------------------------
static func road_count(g: Grid) -> int:
	return g.net.count(Defs.Net.ROAD)

static func car_target(roads: int, population: int) -> int:
	return mini(MAX_CARS, mini(int(roads * 0.45), population / 10 + 2)) if roads > 0 else 0

static func walker_target(roads: int, population: int) -> int:
	return mini(MAX_WALKERS, mini(int(roads * 0.5), population / 14)) if roads > 0 else 0
