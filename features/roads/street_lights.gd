class_name StreetLights
extends Node3D
## A lamp post every few road tiles, with a soft pool of light on the ground at night.
## Purely visual: placed from the road layout, and rebuilt only when roads really change.

const SPACING: int = 3               ## one lamp per this many tiles along a road
const MAX_LAMPS: int = 900
const POST_INSET: float = 0.3        ## post stands this far in from the tile's edge
const LAMP_HEIGHT: float = 3.4
const ARM_LENGTH: float = 0.75
const POOL_SIZE: float = 7.5
const POOL_Y: float = 0.2
const SIDEWALK_Y: float = 0.16
const REFRESH_SECONDS: float = 0.6

var _posts: MultiMeshInstance3D
var _pools: MultiMeshInstance3D
var _post_mat: ShaderMaterial
var _pool_mat: ShaderMaterial
var _net_hash: int = 0
var _dirty: bool = false
var _since: float = 0.0

func _ready() -> void:
	add_to_group(ViewGroups.NIGHT_LISTENERS)
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = load("res://features/roads/street_lamp.gdshader")
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://features/roads/lamp_glow.gdshader")
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * POOL_SIZE
	_posts = _instance(post_mesh(), _post_mat)
	_pools = _instance(quad, _pool_mat)
	_pools.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	GameSession.city_changed.connect(_refresh)
	GameSession.tiles_changed.connect(func(_r: Rect2i) -> void: _dirty = true)

func _instance(mesh: Mesh, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = MAX_LAMPS
	mm.visible_instance_count = 0
	var world: float = Defs.MAP_SIZE * Defs.TILE_SIZE
	mm.custom_aabb = AABB(Vector3.ZERO, Vector3(world, 10.0, world))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	add_child(inst)
	return inst

func set_night(amount: float) -> void:
	_post_mat.set_shader_parameter("night_amount", amount)
	_pool_mat.set_shader_parameter("night_amount", amount)
	_pools.visible = amount > 0.05

func _process(delta: float) -> void:
	_since += delta
	if _dirty and _since >= REFRESH_SECONDS:
		_since = 0.0
		_dirty = false
		if hash(GameSession.state.grid.net) != _net_hash:
			_refresh()

func _refresh() -> void:
	var g: Grid = GameSession.state.grid
	_net_hash = hash(g.net)
	var spots := lamp_spots(g)
	var posts: MultiMesh = _posts.multimesh
	var pools: MultiMesh = _pools.multimesh
	posts.visible_instance_count = spots.size()
	pools.visible_instance_count = spots.size()
	for i in spots.size():
		var t: Transform3D = spots[i]
		posts.set_instance_transform(i, t)
		var head: Vector3 = t * Vector3(ARM_LENGTH, 0.0, 0.0)
		pools.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(head.x, POOL_Y, head.z)))

# --- Pure placement (unit-tested) -------------------------------------------------------
## One transform per lamp, standing on the sidewalk with the arm (+X) reaching over the road.
## Straight tiles only: junctions are busy enough, and lamps there would block the corners.
static func lamp_spots(g: Grid) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for y in g.height:
		for x in g.width:
			if not g.is_road(x, y) or (x + y) % SPACING != 0:
				continue
			var mask: int = g.road_mask(x, y)
			var along_x: bool = mask == (RoadView.E | RoadView.W)
			var along_z: bool = mask == (RoadView.N | RoadView.S)
			if not along_x and not along_z:
				continue
			var far_side: bool = (x + y) % (SPACING * 2) == 0
			var c := Vector3((x + 0.5) * Defs.TILE_SIZE, SIDEWALK_Y, (y + 0.5) * Defs.TILE_SIZE)
			var reach: float = Defs.TILE_SIZE * 0.5 - POST_INSET
			var to_post := Vector3(0.0, 0.0, reach) if along_x else Vector3(reach, 0.0, 0.0)
			if far_side:
				to_post = -to_post
			# Basis maps the mesh's +X arm back towards the road centre.
			out.append(Transform3D(Basis(Vector3.UP, atan2(to_post.z, -to_post.x)), c + to_post))
			if out.size() >= MAX_LAMPS:
				return out
	return out

## Post and arm reaching along +X; the head has vertex alpha 0, which lights up at night.
static func post_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal := Color(0.22, 0.24, 0.26, 1.0)
	var pole := MeshUtil.cylinder(0.05, LAMP_HEIGHT, 5)
	MeshUtil.add(st, pole, Transform3D(Basis.IDENTITY, Vector3.UP * LAMP_HEIGHT * 0.5), metal)
	var arm := BoxMesh.new()
	arm.size = Vector3(ARM_LENGTH, 0.05, 0.05)
	MeshUtil.add(st, arm, Transform3D(Basis.IDENTITY, Vector3(ARM_LENGTH * 0.5, LAMP_HEIGHT, 0.0)), metal)
	var head := BoxMesh.new()
	head.size = Vector3(0.34, 0.08, 0.16)
	MeshUtil.add(st, head, Transform3D(Basis.IDENTITY, Vector3(ARM_LENGTH, LAMP_HEIGHT - 0.05, 0.0)), Color(1.0, 0.92, 0.75, 0.0))
	return st.commit()
