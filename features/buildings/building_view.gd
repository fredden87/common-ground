class_name BuildingView
extends Node3D
## Draws every building as MultiMesh instances, one MultiMesh per (type, level, variant).
## Ticks apply just their delta; commands diff against the state (they don't carry one).

const COL_NORMAL := Color(1.0, 1.0, 1.0, 1.0)
const COL_ABANDONED := Color(1.0, 1.0, 1.0, 0.0)  ## alpha 0: body shader greys it, windows stay dark
const INITIAL_CAPACITY: int = 16
const RISE_SECONDS: float = 0.75     ## new buildings grow out of the ground
const MAX_RISING: int = 48           ## a burst beyond this just appears

signal building_rose(at: Vector3, footprint: float)  ## a brand new building started rising

var animate: bool = true             ## off while a city is installed or the demo is built
var session: Node = null  ## set by _ready in the game; tests inject their own
var buckets := InstanceBuckets.new()
var _meshes: Dictionary = {}     ## bucket key -> MultiMesh
var _abandoned: Dictionary = {}  ## id -> true, for the ones drawn grey
var _rising: Dictionary = {}     ## id -> seconds since it appeared
var _far_view: bool = false

func _ready() -> void:
	add_to_group(ViewGroups.FAR_LISTENERS)
	session = GameSession
	session.city_changed.connect(_on_city_changed)
	session.ticked.connect(apply_delta)
	session.buildings_edited.connect(sync_all)

func _on_city_changed() -> void:
	buckets.clear()
	_abandoned.clear()
	_rising.clear()
	for mm: MultiMesh in _meshes.values():
		mm.visible_instance_count = 0
	var was_animating: bool = animate
	animate = false  # a loaded or joined city is already standing
	sync_all()
	animate = was_animating

## Swaps every bucket's mesh; instance data stays where it is.
func set_far_view(on: bool) -> void:
	_far_view = on
	for key: Vector3i in _meshes:
		(_meshes[key] as MultiMesh).mesh = BuildingFactory.mesh_for(key.x, key.y, key.z, on)

func _process(delta: float) -> void:
	if _rising.is_empty():
		return
	for id: int in _rising.keys():
		_rising[id] += delta
		var b: Dictionary = session.state.buildings.get(id, {})
		if b.is_empty() or not buckets.has(id):
			_rising.erase(id)
			continue
		var done: bool = _rising[id] >= RISE_SECONDS
		if done:
			_rising.erase(id)
		_write(_meshes[buckets.key_of(id)], buckets.slot_of(id), b, _abandoned.has(id))

## Bring everything in line with the state. Costs one dictionary pass, no mesh rebuilds.
func sync_all() -> void:
	var state: CityState = session.state
	for id: int in buckets.ids():
		if not state.buildings.has(id):
			_remove(id)
	for id: int in state.buildings:
		_upsert(state.buildings[id])

## Apply one tick's changes only.
func apply_delta(delta: Dictionary) -> void:
	for id: int in delta["removed"]:
		if buckets.has(id):
			_remove(id)
	for b: Dictionary in delta["added"]:
		_upsert(b)
	for b: Dictionary in delta["updated"]:
		_upsert(b)

func _upsert(b: Dictionary) -> void:
	var id: int = b["id"]
	var key := bucket_key(b)
	var abandoned: bool = int(b["abandoned"]) == 1
	var is_new: bool = not buckets.has(id)
	var regrown: bool = false
	if buckets.has(id):
		if buckets.key_of(id) == key and _abandoned.has(id) == abandoned:
			return  # most updates are happiness counters with no visible effect
		regrown = buckets.key_of(id) != key
		_remove(id)
	if animate and (is_new or regrown) and _rising.size() < MAX_RISING:
		_rising[id] = 0.0
		if is_new:
			var at: Transform3D = instance_transform(b)
			building_rose.emit(at.origin, float(maxi(int(b["w"]), int(b["h"]))) * Defs.TILE_SIZE)
	if abandoned:
		_abandoned[id] = true
	var slot := buckets.add(id, key)
	var mm := _multimesh(key, slot + 1)
	mm.visible_instance_count = buckets.count_in(key)
	_write(mm, slot, b, abandoned)

func _remove(id: int) -> void:
	var r := buckets.remove(id)
	_abandoned.erase(id)
	_rising.erase(id)
	var mm: MultiMesh = _meshes[r["key"]]
	mm.visible_instance_count = buckets.count_in(r["key"])
	if int(r["moved_id"]) != -1:
		var moved: Dictionary = session.state.buildings.get(r["moved_id"], {})
		if not moved.is_empty():
			_write(mm, r["slot"], moved, _abandoned.has(r["moved_id"]))

func _write(mm: MultiMesh, slot: int, b: Dictionary, abandoned: bool) -> void:
	var xform := instance_transform(b)
	if _rising.has(int(b["id"])):
		xform.basis = xform.basis.scaled(rise_scale(float(_rising[int(b["id"])]) / RISE_SECONDS))
	mm.set_instance_transform(slot, xform)
	mm.set_instance_color(slot, COL_ABANDONED if abandoned else COL_NORMAL)
	mm.set_instance_custom_data(slot, instance_custom(b, abandoned))

func _multimesh(key: Vector3i, needed: int) -> MultiMesh:
	if not _meshes.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = BuildingFactory.mesh_for(key.x, key.y, key.z, _far_view)
		mm.instance_count = INITIAL_CAPACITY
		var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
		mm.custom_aabb = AABB(Vector3.ZERO, Vector3(world, 80.0, world))
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		add_child(inst)
		_meshes[key] = mm
	var mesh: MultiMesh = _meshes[key]
	if needed > mesh.instance_count:
		_grow(mesh, key, needed)
	return mesh

## Resizing a MultiMesh wipes it, so every instance is written again.
func _grow(mm: MultiMesh, key: Vector3i, needed: int) -> void:
	mm.instance_count = maxi(needed, mm.instance_count * 2)
	var ids := buckets.ids_in(key)
	for slot in ids.size():
		var b: Dictionary = session.state.buildings.get(ids[slot], {})
		if not b.is_empty():
			_write(mm, slot, b, _abandoned.has(ids[slot]))

# --- Pure mapping (unit-tested) ----------------------------------------------------------
## Scale during the rise, for progress 0..1: climbs fast and settles with a slight overshoot.
static func rise_scale(progress: float) -> Vector3:
	var t: float = clampf(progress, 0.0, 1.0)
	var eased: float = 1.0 - pow(1.0 - t, 3.0)
	var y: float = maxf(eased + sin(t * PI) * 0.08, 0.02)
	var w: float = lerpf(0.86, 1.0, eased)
	return Vector3(w, y, w)

## INSTANCE_CUSTOM for the body shader: r = random per building, g = weathering 0..1.
static func instance_custom(b: Dictionary, abandoned: bool) -> Color:
	var s: int = int(b.get("seed", b["id"]))
	var random: float = float(posmod(hash(s), 1024)) / 1023.0
	var age: float = float(posmod(hash(s + 7), 1024)) / 1023.0
	return Color(random, 1.0 if abandoned else lerpf(0.1, 0.7, age), 0.0, 0.0)

## Which mesh a building uses. Placed buildings have one model; grown ones vary by seed.
static func bucket_key(b: Dictionary) -> Vector3i:
	var t: int = int(b["type"])
	if not Defs.is_grown(t):
		return Vector3i(t, 1, 0)
	return Vector3i(t, int(b["level"]), posmod(int(b.get("seed", b["id"])), BuildingFactory.VARIANTS))

## Centre of the footprint; grown buildings get a seed-based quarter turn for variety.
static func instance_transform(b: Dictionary) -> Transform3D:
	var pos := Vector3((int(b["x"]) + int(b["w"]) * 0.5) * Defs.TILE_SIZE, 0.0,
		(int(b["y"]) + int(b["h"]) * 0.5) * Defs.TILE_SIZE)
	var turns: int = 0
	if Defs.is_grown(int(b["type"])):
		turns = posmod(int(b.get("seed", b["id"])) >> 8, 4)
	return Transform3D(Basis(Vector3.UP, turns * PI * 0.5), pos)
