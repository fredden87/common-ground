class_name CityState
extends RefCounted
## All authoritative game data. Serialisable to a JSON-safe Dictionary.

const VERSION: int = 1
const BUILDING_INT_FIELDS: Array[String] = [
	"id", "type", "zone", "level", "x", "y", "w", "h", "pop", "jobs", "abandoned", "abandoned_days", "distress_days", "happiness", "owner",
]

var seed_value: int = 0
var grid: Grid
## id -> { id, type, zone, level, x, y, w, h, pop, jobs, abandoned_days, ... }
var buildings: Dictionary = {}
var next_id: int = 1
var money: int = Defs.START_MONEY
var day: int = 0  ## days since start
var tax_rate: int = Defs.DEFAULT_TAX_RATE
var speed: int = 1
var stats: Dictionary = {}    ## derived numbers (population, jobs, demand…)
var history: Dictionary = {}  ## name -> Array of monthly values
var unlocked: Array[String] = []
var rng_state: int = 0
## Derived per-tile layers (not serialised; rebuilt by Happiness.compute_layers).
var coverage := PackedByteArray()    ## Defs.Cover bitmask
var pollution := PackedByteArray()   ## 0..255
var land_value := PackedByteArray()  ## 0..100

## A fresh city on a generated map.
static func create(seed_v: int, w: int = Defs.MAP_SIZE, h: int = Defs.MAP_SIZE) -> CityState:
	var s := CityState.new()
	s.seed_value = seed_v
	s.grid = MapGen.generate(seed_v, w, h)
	s.rng_state = Rng.new(seed_v ^ 0x5eed).get_state()
	return s

func _init() -> void:
	grid = Grid.new()

# --- Date --------------------------------------------------------------------
func month() -> int:
	return (day / Defs.DAYS_PER_MONTH) % Defs.MONTHS_PER_YEAR

func year() -> int:
	return day / (Defs.DAYS_PER_MONTH * Defs.MONTHS_PER_YEAR)

func day_of_month() -> int:
	return day % Defs.DAYS_PER_MONTH

# --- Buildings ---------------------------------------------------------------
## Create a building occupying rect r and stamp its id into the grid.
func add_building(btype: int, r: Rect2i, extra: Dictionary = {}) -> int:
	var id: int = next_id
	next_id += 1
	var b: Dictionary = {
		"id": id, "type": btype, "zone": Defs.ZONE_FOR_BTYPE.get(btype, Defs.Zone.NONE),
		"level": 1, "x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y,
		"pop": 0, "jobs": 0, "abandoned": 0, "abandoned_days": 0, "distress_days": 0,
		"happiness": Defs.DEFAULT_HAPPINESS,
	}
	b.merge(extra, true)
	buildings[id] = b
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			grid.set_building(x, y, id)
	return id

## Remove a building and clear its tiles. Returns its rect (empty if unknown id).
func remove_building(id: int) -> Rect2i:
	if not buildings.has(id):
		return Rect2i()
	var r := building_rect(id)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if grid.get_building(x, y) == id:
				grid.set_building(x, y, 0)
	buildings.erase(id)
	return r

func building_rect(id: int) -> Rect2i:
	var b: Dictionary = buildings[id]
	return Rect2i(b["x"], b["y"], b["w"], b["h"])

func building_at(x: int, y: int) -> Dictionary:
	if not grid.in_bounds(x, y):
		return {}
	return buildings.get(grid.get_building(x, y), {})

# --- Serialisation -------------------------------------------------------------
func to_dict() -> Dictionary:
	var ids: Array = buildings.keys()
	ids.sort()
	var blist: Array = []
	for id in ids:
		blist.append(buildings[id].duplicate(true))
	return {
		"version": VERSION,
		"seed": seed_value,
		"width": grid.width, "height": grid.height,
		"terrain": Marshalls.raw_to_base64(grid.terrain),
		"net": Marshalls.raw_to_base64(grid.net),
		"zone": Marshalls.raw_to_base64(grid.zone),
		"building": Marshalls.raw_to_base64(grid.building.to_byte_array()),
		"power": Marshalls.raw_to_base64(grid.power),
		"water": Marshalls.raw_to_base64(grid.water),
		"buildings": blist,
		"next_id": next_id,
		"money": money,
		"day": day,
		"tax_rate": tax_rate,
		"speed": speed,
		"stats": stats.duplicate(true),
		"history": history.duplicate(true),
		"unlocked": unlocked.duplicate(),
		"rng_state": str(rng_state),  # string: 64-bit state must survive JSON doubles
	}

static func from_dict(d: Dictionary) -> CityState:
	var s := CityState.new()
	s.seed_value = int(d.get("seed", 0))
	var g := Grid.new(int(d["width"]), int(d["height"]))
	g.terrain = Marshalls.base64_to_raw(d["terrain"])
	g.net = Marshalls.base64_to_raw(d["net"])
	g.zone = Marshalls.base64_to_raw(d["zone"])
	g.building = Marshalls.base64_to_raw(d["building"]).to_int32_array()
	g.power = Marshalls.base64_to_raw(d["power"])
	g.water = Marshalls.base64_to_raw(d["water"])
	s.grid = g
	for raw in d.get("buildings", []):
		var b: Dictionary = (raw as Dictionary).duplicate(true)
		for k in BUILDING_INT_FIELDS:
			if b.has(k):
				b[k] = int(b[k])
		s.buildings[b["id"]] = b
	s.next_id = int(d.get("next_id", 1))
	s.money = int(d.get("money", Defs.START_MONEY))
	s.day = int(d.get("day", 0))
	s.tax_rate = int(d.get("tax_rate", Defs.DEFAULT_TAX_RATE))
	s.speed = int(d.get("speed", 1))
	s.stats = (d.get("stats", {}) as Dictionary).duplicate(true)
	s.history = (d.get("history", {}) as Dictionary).duplicate(true)
	s.unlocked.assign(d.get("unlocked", []))
	s.rng_state = str(d.get("rng_state", "0")).to_int()
	return s

func duplicate_state() -> CityState:
	return CityState.from_dict(to_dict())

## Deterministic digest of the whole state, independent of dict insertion order
## and of int/float representation (so it matches after a JSON round-trip).
func checksum() -> String:
	var d := to_dict()
	var text: String = JSON.stringify(_canon(d), "", true)
	return text.md5_text()

static func _canon(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			var f: float = v
			return int(f) if f == floorf(f) and absf(f) < 1e15 else snappedf(f, 0.0001)
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for k in (v as Dictionary).keys():
				out[str(k)] = _canon(v[k])
			return out
		TYPE_ARRAY:
			var arr: Array = []
			for e in v:
				arr.append(_canon(e))
			return arr
	return v
