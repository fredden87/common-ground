class_name AmbientView
extends Node3D
## Atmosphere: chimney smoke, circling birds and the dust of construction.

const PUFFS_PER_SOURCE: int = 5
const MAX_PUFFS: int = 400
const SYNC_SECONDS: float = 2.0
const DUST_POOL: int = 36
const DUST_PER_BUILDING: int = 4
const DUST_SECONDS: float = 1.1
const BIRD_COUNT: int = 16
const FLOCKS: int = 2
const BIRD_HEIGHT: float = 44.0
const BIRD_ORBIT: float = 70.0
const BIRD_SPEED: float = 0.14
const NIGHT_HIDES_BIRDS: float = 0.5

var _smoke: MultiMesh
var _smoke_mat: ShaderMaterial
var _dust: MultiMesh
var _birds: MultiMesh
var _birds_node: MultiMeshInstance3D
var _dust_age: PackedFloat32Array = PackedFloat32Array()
var _dust_size: PackedFloat32Array = PackedFloat32Array()
var _dust_next: int = 0
var _dust_live: int = 0
var _since_sync: float = SYNC_SECONDS
var _clock: float = 0.0
var _map_centre: Vector3

func _ready() -> void:
	add_to_group(ViewGroups.NIGHT_LISTENERS)
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	_map_centre = Vector3(world * 0.5, 0.0, world * 0.5)
	_smoke_mat = _puff_material(true, Color(0.86, 0.84, 0.82), 0.5)
	_smoke = _puff_layer(MAX_PUFFS, _smoke_mat)
	_dust = _puff_layer(DUST_POOL * DUST_PER_BUILDING, _puff_material(false, Color(0.72, 0.62, 0.48), 0.6))
	_dust_age.resize(_dust.instance_count)
	_dust_age.fill(1.0)
	_dust_size.resize(_dust.instance_count)
	_build_birds()
	GameSession.city_changed.connect(_sync_smoke)
	var view: Node = get_parent().get_node_or_null("BuildingView")
	if view != null:
		view.building_rose.connect(add_dust)

func _puff_material(looping: bool, tint: Color, opacity: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://features/atmosphere/puff.gdshader")
	mat.set_shader_parameter("looping", looping)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", opacity)
	return mat

func _puff_layer(count: int, mat: Material) -> MultiMesh:
	var quad := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = count
	mm.visible_instance_count = 0
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	mm.custom_aabb = AABB(Vector3(0.0, 0.0, 0.0), Vector3(world, 60.0, world))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return mm

func _build_birds() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://features/atmosphere/bird.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(0.0, 0.0, 0.34))
		st.add_vertex(Vector3(s * 1.15, 0.0, -0.2))
		st.add_vertex(Vector3(0.0, 0.0, -0.34))
	_birds = MultiMesh.new()
	_birds.transform_format = MultiMesh.TRANSFORM_3D
	_birds.mesh = st.commit()
	_birds.instance_count = BIRD_COUNT
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	_birds.custom_aabb = AABB(Vector3(-100.0, 0.0, -100.0), Vector3(world + 200.0, 90.0, world + 200.0))
	_birds_node = MultiMeshInstance3D.new()
	_birds_node.multimesh = _birds
	_birds_node.material_override = mat
	_birds_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_birds_node)

func set_night(amount: float) -> void:
	_birds_node.visible = amount < NIGHT_HIDES_BIRDS
	_smoke_mat.set_shader_parameter("tint", Color(0.86, 0.84, 0.82).lerp(Color(0.16, 0.18, 0.26), amount))

func add_dust(at: Vector3, footprint: float) -> void:
	for i in DUST_PER_BUILDING:
		var slot: int = _dust_next
		_dust_next = (_dust_next + 1) % _dust_age.size()
		_dust_age[slot] = 0.0
		_dust_size[slot] = footprint * randf_range(0.7, 1.1)
		var offset := Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4)) * footprint
		_dust.set_instance_transform(slot, Transform3D(Basis.IDENTITY, at + offset))
	_dust_live = _dust_age.size()
	_dust.visible_instance_count = _dust_age.size()

func _process(delta: float) -> void:
	_since_sync += delta
	_clock += delta
	if GameSession.state != null and _since_sync >= SYNC_SECONDS:
		_sync_smoke()
	_step_dust(delta)
	if _birds_node.visible:
		_step_birds()

func _step_dust(delta: float) -> void:
	if _dust_live == 0:
		return
	var alive: int = 0
	for i in _dust_age.size():
		if _dust_age[i] < 1.0:
			_dust_age[i] += delta / DUST_SECONDS
			alive += 1
		_dust.set_instance_custom_data(i, Color(_dust_age[i], _dust_size[i], 0.0, 0.0))
	if alive == 0:
		_dust_live = 0
		_dust.visible_instance_count = 0

func _step_birds() -> void:
	for i in BIRD_COUNT:
		var flock: int = i % FLOCKS
		var heading: float = _clock * BIRD_SPEED + flock * 2.4
		var centre := _map_centre + Vector3(sin(flock * 3.1) * 90.0, BIRD_HEIGHT + flock * 9.0, cos(flock * 1.7) * 90.0)
		var rank: int = i / FLOCKS
		var side: float = -1.0 if rank % 2 == 0 else 1.0
		var trail: float = rank * 0.035
		var angle: float = heading - trail
		var radius: float = BIRD_ORBIT + side * rank * 1.9
		var pos := centre + Vector3(cos(angle), 0.0, sin(angle)) * radius
		pos.y += sin(_clock * 0.4 + rank) * 1.2
		_birds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -angle), pos))

func _sync_smoke() -> void:
	_since_sync = 0.0
	if GameSession.state == null:
		return
	var sources := smoke_sources(GameSession.state)
	var count: int = mini(sources.size() * PUFFS_PER_SOURCE, MAX_PUFFS)
	for i in count:
		var src: Vector3 = sources[i / PUFFS_PER_SOURCE]
		_smoke.set_instance_transform(i, Transform3D(Basis.IDENTITY, src))
		var phase: float = float(i % PUFFS_PER_SOURCE) / PUFFS_PER_SOURCE + fposmod(src.x * 0.37, 1.0)
		_smoke.set_instance_custom_data(i, Color(fposmod(phase, 1.0), 0.0, 0.0, 0.0))
	_smoke.visible_instance_count = count

# --- Pure placement (unit-tested) -------------------------------------------------------
## World position of the top of every working chimney and cooling tower.
static func smoke_sources(state: CityState) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for id: int in state.buildings:
		var b: Dictionary = state.buildings[id]
		if int(b["abandoned"]) == 1:
			continue
		var xform: Transform3D = BuildingView.instance_transform(b)
		for local: Vector3 in chimney_tops(int(b["type"]), int(b["level"])):
			out.append(xform * local)
	return out

## Chimney tops in a building's own space; matches BuildingFactory and BuildingsPlaced.
static func chimney_tops(btype: int, level: int) -> Array[Vector3]:
	var tops: Array[Vector3] = []
	match btype:
		Defs.BType.IND:
			if level == 2:
				tops.append(Vector3(1.1, 8.3, 1.1))
			elif level >= 3:
				tops.append(Vector3(1.05, 13.1, 1.05))
				tops.append(Vector3(0.15, 11.6, 1.05))
		Defs.BType.POWER_PLANT:
			tops.append(Vector3(-4.2, 16.7, -3.7))
			tops.append(Vector3(3.0, 10.4, -2.8))
			tops.append(Vector3(3.0, 10.4, 2.8))
	return tops
