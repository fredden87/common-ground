extends TestCase
## Safety net for refactors: a fixed seed, scripted commands and 200 ticks must always end in the
## recorded state. A change to the tick order, an RNG draw or a rule the script reaches changes the
## checksum (bankruptcy is not reached). Only update GOLDEN for an intended rule change, never for
## a refactor.

const SEED: int = 4242
const SIZE: int = 48
const TICKS: int = 200
const GOLDEN := "0e81a6c98d1fedaf9cd1e56f352f9bb1"

var _state: CityState
var _removed: int = 0
var _levelled: int = 0
var _spawned: int = 0
var _bulldozed: int = 0

func _do(cmd: Dictionary) -> void:
	assert_eq(Commands.try_apply(_state, cmd), "", str(cmd))

func _line(type: String, a: Vector2i, b: Vector2i) -> void:
	_do({"type": type, "ax": a.x, "ay": a.y, "bx": b.x, "by": b.y})

func _rect(type: String, r: Rect2i, zone: int = Defs.Zone.NONE) -> void:
	_do({"type": type, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y, "zone": zone})

func _place(btype: int, x: int, y: int) -> void:
	_do({"type": Commands.PLACE_BUILDING, "btype": btype, "x": x, "y": y, "player_id": 1})

func _run(ticks: int) -> void:
	for i in ticks:
		var delta := Simulation.tick(_state)
		_spawned += (delta["added"] as Array).size()
		_removed += (delta["removed"] as Array).size()
	for id: int in _state.buildings:
		_levelled = maxi(_levelled, int(_state.buildings[id]["level"]))

## Generated map, then a cleared site with one pond for the pump; the rest keeps its trees.
func _prepare() -> void:
	_state = MapGen.new_city(SEED, SIZE, SIZE)
	_state.money = 200000
	for y in range(4, 34):
		for x in range(4, 44):
			if _state.grid.get_terrain(x, y) == Defs.Terrain.WATER:
				_state.grid.set_terrain(x, y, Defs.Terrain.GRASS)
	for y in range(6, 9):
		for x in range(6, 9):
			_state.grid.set_terrain(x, y, Defs.Terrain.WATER)
	Utilities.recompute(_state)

func _play() -> void:
	_prepare()
	for y in [11, 17, 23]:
		_line(Commands.ROAD_LINE, Vector2i(6, y), Vector2i(40, y))
	_line(Commands.ROAD_LINE, Vector2i(6, 11), Vector2i(6, 29))
	_place(Defs.BType.POWER_PLANT, 7, 18)
	_place(Defs.BType.WATER_PUMP, 7, 9)
	_rect(Commands.ZONE_RECT, Rect2i(12, 12, 20, 5), Defs.Zone.R)
	_rect(Commands.ZONE_RECT, Rect2i(12, 18, 10, 5), Defs.Zone.C)
	_rect(Commands.ZONE_RECT, Rect2i(24, 18, 12, 5), Defs.Zone.I)
	# A separate suburb on its own power line, cut off later so it is abandoned and collapses.
	_line(Commands.ROAD_LINE, Vector2i(14, 30), Vector2i(24, 30))
	_line(Commands.POWER_LINE, Vector2i(14, 24), Vector2i(14, 29))
	_rect(Commands.ZONE_RECT, Rect2i(15, 31, 8, 2), Defs.Zone.R)
	_run(30)
	_do({"type": Commands.SET_TAX, "rate": 11})
	_rect(Commands.BULLDOZE_RECT, Rect2i(14, 25, 1, 3))
	_rect(Commands.DEZONE_RECT, Rect2i(30, 12, 2, 2))
	_run(70)
	_place(Defs.BType.POLICE, 34, 12)
	_place(Defs.BType.PARK, 34, 15)
	_do({"type": Commands.SET_SPEED, "speed": 2})
	# Bulldoze factories and the road beside them, then lay an L-shaped detour.
	var block := Rect2i(28, 20, 3, 4)
	_bulldozed = CommandUtil.buildings_in(_state, block).size()
	_rect(Commands.BULLDOZE_RECT, block)
	_do({"type": Commands.ROAD_LINE, "ax": 27, "ay": 23, "bx": 31, "by": 26, "vertical_first": true})
	_run(TICKS - 100)

func test_scripted_city_matches_the_recorded_checksum() -> void:
	_play()
	# Prove the script reaches every pass, so the checksum really covers them.
	assert_true(_spawned > 50, "growth (%d)" % _spawned)
	assert_eq(_levelled, Defs.MAX_LEVEL, "level-ups")
	assert_true(_removed > 0, "abandonment and collapse")
	assert_true(_bulldozed > 0, "buildings bulldozed")
	assert_true(_state.unlocked.has("police"), "milestone")
	assert_eq((_state.history["money"] as Array).size(), TICKS / Defs.DAYS_PER_MONTH, "monthly budgets")
	assert_eq(_state.checksum(), GOLDEN)
