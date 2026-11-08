class_name BuildingView
extends Node3D
## Draws every building as MultiMesh instances, one MultiMesh per (type, level, variant).
## Ticks apply just their delta; commands diff against the state (they don't carry one).

const COL_NORMAL := Color(1.0, 1.0, 1.0, 1.0)
const COL_ABANDONED := Color(1.0, 1.0, 1.0, 0.0)  ## alpha 0: body shader greys it, windows stay dark
const INITIAL_CAPACITY: int = 16

var session: Node = null  ## set by _ready in the game; tests inject their own
var buckets := InstanceBuckets.new()
var _meshes: Dictionary = {}     ## bucket key -> MultiMesh
var _abandoned: Dictionary = {}  ## id -> true, for the ones drawn grey

func _ready() -> void:
	session = GameSession
	session.city_changed.connect(_on_city_changed)
	session.ticked.connect(apply_delta)
	session.buildings_edited.connect(sync_all)

func _on_city_changed() -> void:
	buckets.clear()
	_abandoned.clear()
	for mm: MultiMesh in _meshes.values():
		mm.visible_instance_count = 0
	sync_all()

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
	if buckets.has(id):
		if buckets.key_of(id) == key and _abandoned.has(id) == abandoned:
			return  # most updates are happiness counters with no visible effect
		_remove(id)
	if abandoned:
		_abandoned[id] = true
	var slot := buckets.add(id, key)
	var mm := _multimesh(key, slot + 1)
	mm.visible_instance_count = buckets.count_in(key)
	_write(mm, slot, b, abandoned)

func _remove(id: int) -> void:
	var r := buckets.remove(id)
	_abandoned.erase(id)
	var mm: MultiMesh = _meshes[r["key"]]
	mm.visible_instance_count = buckets.count_in(r["key"])
	if int(r["moved_id"]) != -1:
		var moved: Dictionary = session.state.buildings.get(r["moved_id"], {})
		if not moved.is_empty():
			_write(mm, r["slot"], moved, _abandoned.has(r["moved_id"]))

func _write(mm: MultiMesh, slot: int, b: Dictionary, abandoned: bool) -> void:
	mm.set_instance_transform(slot, instance_transform(b))
	mm.set_instance_color(slot, COL_ABANDONED if abandoned else COL_NORMAL)

func _multimesh(key: Vector3i, needed: int) -> MultiMesh:
	if not _meshes.has(key):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = BuildingFactory.mesh_for(key.x, key.y, key.z)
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
