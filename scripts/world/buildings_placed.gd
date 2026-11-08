class_name BuildingsPlaced
extends RefCounted
## Player-placed buildings: each has one recognisable shape and fills its footprint.

const GLASS := Color("2d4257")

static func build(p: BuildingParts, btype: int) -> void:
	match btype:
		Defs.BType.POWER_PLANT: _plant(p)
		Defs.BType.WATER_PUMP: _pump(p)
		Defs.BType.POLICE: _police(p)
		Defs.BType.FIRE: _fire(p)
		Defs.BType.CLINIC: _clinic(p)
		Defs.BType.SCHOOL: _school(p)
		Defs.BType.PARK: _park(p)
		_: p.box(Vector2.ZERO, 0.0, Vector3(2, 2, 2), Color.MAGENTA)

static func _plant(p: BuildingParts) -> void:
	var concrete := Color("c4c0b6")
	p.box(Vector2.ZERO, 0.0, Vector3(11.4, 0.25, 11.4), Color("8f8c84"))
	var hall := Vector3(5.4, 6.0, 9.6)
	p.wall(Vector2(-2.9, 0.0), 0.25, hall, Color("b88a5b"), BuildingParts.STYLE_BRICK)
	p.windows(Vector2(-2.9, 0.0), 2.4, Vector3(hall.x, 2.4, hall.z), 1, 6, GLASS, 0.6)
	p.gable(Vector2(-2.9, 0.0), 6.25, 5.4, 9.6, 1.4, Color("7a4f3a"), Color("b88a5b"), 0.1)
	for z: float in [-2.8, 2.8]:
		p.cylinder(Vector2(3.0, z), 0.25, 2.6, 1.55, 8.5, concrete, 18)
		p.cylinder(Vector2(3.0, z), 8.75, 1.55, 1.8, 1.6, concrete.lightened(0.1), 14)
	p.cylinder(Vector2(-4.2, -3.7), 7.6, 0.5, 0.36, 9.0, Color("8a5a48"))

static func _pump(p: BuildingParts) -> void:
	p.box(Vector2.ZERO, 0.0, Vector3(7.4, 0.25, 7.4), Color("9a978e"))
	p.cylinder(Vector2(-1.3, -1.2), 0.25, 1.9, 1.9, 3.8, Color("5e93b8"), 14)
	p.cylinder(Vector2(-1.3, -1.2), 4.05, 1.95, 0.5, 0.9, Color("86b4d0"), 14)
	var house := Vector3(3.0, 2.8, 2.6)
	p.wall(Vector2(1.7, 1.9), 0.25, house, Color("e4e0d4"), BuildingParts.STYLE_PLASTER)
	p.windows(Vector2(1.7, 1.9), 0.25, house, 1, 2, GLASS, 0.4)
	p.box(Vector2(1.7, 1.9), 3.05, Vector3(3.3, 0.25, 2.9), Color("3f7da6"))

static func _police(p: BuildingParts) -> void:
	var size := Vector3(6.8, 5.2, 6.0)
	BuildingDetails.lot_civic(p, 7.7, 7.7)
	p.wall(Vector2.ZERO, 0.0, size, Color("eef0f2"), BuildingParts.STYLE_PANEL)
	p.windows(Vector2.ZERO, 0.0, size, 2, 5, GLASS, 0.7)
	p.box(Vector2.ZERO, 2.3, Vector3(size.x + 0.08, 0.5, size.z + 0.08), Color("2f5fa8"))
	p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.15, 0.3, size.z + 0.15), Color("2f5fa8"))
	p.cylinder(Vector2.ZERO, size.y + 0.3, 0.42, 0.42, 0.55, Color("d6392f"), 8)

static func _fire(p: BuildingParts) -> void:
	var size := Vector3(4.8, 4.6, 6.4)
	var red := Color("c8402f")
	BuildingDetails.lot_civic(p, 7.7, 7.7)
	p.wall(Vector2(-1.1, 0.0), 0.0, size, red, BuildingParts.STYLE_BRICK)
	p.windows(Vector2(-1.1, 0.0), 2.4, Vector3(size.x, 2.0, size.z), 1, 4, GLASS, 0.6)
	for z: float in [-1.6, 1.6]:  # engine bay doors
		p.box(Vector2(-3.52, z), 0.0, Vector3(0.1, 2.3, 2.2), Color("eae6da"))
	p.box(Vector2(-1.1, 0.0), size.y, Vector3(size.x + 0.15, 0.25, size.z + 0.15), Color("efe9dc"))
	var tower := Vector3(1.9, 9.5, 1.9)
	p.wall(Vector2(2.5, -2.0), 0.0, tower, Color("e0d6c2"), BuildingParts.STYLE_BRICK)
	p.windows(Vector2(2.5, -2.0), 6.8, Vector3(tower.x, 1.8, tower.z), 1, 1, GLASS, 0.5)
	p.gable(Vector2(2.5, -2.0), tower.y, tower.x, tower.z, 1.0, red, Color("e0d6c2"))

static func _clinic(p: BuildingParts) -> void:
	var size := Vector3(6.6, 6.2, 6.6)
	var white := Color("f4f3ee")
	BuildingDetails.lot_civic(p, 7.7, 7.7)
	p.wall(Vector2.ZERO, 0.0, size, white, BuildingParts.STYLE_PANEL)
	p.windows(Vector2.ZERO, 0.0, size, 2, 4, GLASS, 0.8)
	p.box(Vector2.ZERO, size.y, Vector3(size.x + 0.12, 0.2, size.z + 0.12), Color("cfd8dc"))
	var red := Color("d8352f")
	var y: float = size.y + 0.2
	p.box(Vector2.ZERO, y, Vector3(3.3, 0.14, 1.0), red)
	p.box(Vector2.ZERO, y, Vector3(1.0, 0.14, 3.3), red)

static func _school(p: BuildingParts) -> void:
	var brick := Color("c7734d")
	var wing := Vector3(10.6, 5.6, 3.4)
	p.wall(Vector2(0.0, -1.9), 0.0, wing, brick, BuildingParts.STYLE_BRICK)
	p.windows(Vector2(0.0, -1.9), 0.0, wing, 2, 9, GLASS, 0.5)
	p.gable(Vector2(0.0, -1.9), wing.y, wing.x, wing.z, 1.3, Color("6f4a3a"), brick)
	var yard := Vector3(10.6, 0.08, 3.4)
	p.box(Vector2(0.0, 1.9), 0.0, yard, Color("c8b48a"))
	p.cylinder(Vector2(-4.4, 2.9), 0.0, 0.07, 0.07, 6.0, Color("d7d3c9"), 5)
	p.box(Vector2(-3.75, 2.9), 5.0, Vector3(1.3, 0.8, 0.05), Color("d94f3d"))
	BuildingDetails.hedge_row(p, Vector2(2.0, 3.4), 6.2)

static func _park(p: BuildingParts) -> void:
	var lawn := Color("6fa84a")
	p.box(Vector2.ZERO, 0.0, Vector3(7.7, 0.14, 7.7), lawn)
	p.box(Vector2.ZERO, 0.14, Vector3(7.7, 0.03, 0.9), Color("dcc99c"))
	p.box(Vector2.ZERO, 0.14, Vector3(0.9, 0.03, 7.7), Color("dcc99c"))
	p.cylinder(Vector2(2.1, 2.1), 0.14, 1.3, 1.3, 0.06, Color("4f9fc0"), 14)
	var spots: Array[Vector2] = [Vector2(-2.2, -2.3), Vector2(2.3, -2.1), Vector2(-2.2, 2.2)]
	for s in spots:
		p.cylinder(s, 0.14, 0.17, 0.17, 1.5, Color("5c4331"), 6)
		p.blob(s, 1.4, p.rng.randf_range(1.15, 1.45), p.rng.randf_range(2.4, 3.0), Color("3e7f3a"))
