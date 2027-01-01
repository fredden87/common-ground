# layer: sim
class_name Defs
extends RefCounted
## Constants that several slices share. A constant only one slice uses lives in that slice's sim
## class (for example Growth, Demand, Happiness, Economy, Milestones, Utilities).
## No magic numbers elsewhere in sim code.

const MAP_SIZE: int = 128
const TILE_SIZE: float = 4.0  ## world units (metres) per tile
const CHUNK_SIZE: int = 16

# --- Tile layers -----------------------------------------------------------
enum Terrain { GRASS = 0, WATER = 1, TREES = 2 }
enum Net { NONE = 0, ROAD = 1, POWER_LINE = 2 }  ## "network" layer: road or power line
enum Zone { NONE = 0, R = 1, C = 2, I = 3 }

# --- Buildings -------------------------------------------------------------
enum BType {
	NONE = 0,
	RES = 1, COM = 2, IND = 3,  # grown (zoned) buildings
	POWER_PLANT = 10, WATER_PUMP = 11,
	POLICE = 20, FIRE = 21, CLINIC = 22, SCHOOL = 23, PARK = 24,
}

## Footprint (w, h) in tiles for placeable buildings. Grown buildings are 1×1.
const FOOTPRINT: Dictionary = {
	BType.RES: Vector2i(1, 1),
	BType.COM: Vector2i(1, 1),
	BType.IND: Vector2i(1, 1),
	BType.POWER_PLANT: Vector2i(3, 3),
	BType.WATER_PUMP: Vector2i(2, 2),
	BType.POLICE: Vector2i(2, 2),
	BType.FIRE: Vector2i(2, 2),
	BType.CLINIC: Vector2i(2, 2),
	BType.SCHOOL: Vector2i(3, 2),
	BType.PARK: Vector2i(2, 2),
}

## Purchase cost of placeable buildings ($).
const BUILDING_COST: Dictionary = {
	BType.POWER_PLANT: 3000,
	BType.WATER_PUMP: 2000,
	BType.POLICE: 1500,
	BType.FIRE: 1500,
	BType.CLINIC: 2000,
	BType.SCHOOL: 2500,
	BType.PARK: 500,
}

const ZONE_FOR_BTYPE: Dictionary = { BType.RES: Zone.R, BType.COM: Zone.C, BType.IND: Zone.I }
const BTYPE_FOR_ZONE: Dictionary = { Zone.R: BType.RES, Zone.C: BType.COM, Zone.I: BType.IND }

# --- Costs (per tile) --------------------------------------------------------
const COST_ROAD: int = 10
const COST_ZONE: int = 5
const COST_BULLDOZE: int = 2
const COST_POWER_LINE: int = 5
const COST_TREE_CLEAR: int = 1

const ZONE_ROAD_DISTANCE: int = 3  ## zoned tiles must be within this many tiles of a road

# --- Economy / time ----------------------------------------------------------
const START_MONEY: int = 50000
const DEFAULT_TAX_RATE: int = 9
const MAX_TAX_RATE: int = 20
const DAYS_PER_MONTH: int = 30
const MONTHS_PER_YEAR: int = 12
const TICK_SECONDS: float = 0.5  ## real seconds per game day at 1× speed
const SPEEDS: Array[int] = [0, 1, 2, 4]
const MAX_TICKS_PER_FRAME: int = 3  ## after a long frame, drop backlog instead of spiralling
const DEFAULT_SEED: int = 20261108
const LOCAL_PLAYER_ID: int = 1
const PLAYER_COLORS: Array[Color] = [
	Color("e8604c"), Color("f0b43c"), Color("4cc38a"), Color("46a6e8"), Color("9a78e6"), Color("e873b4"),
]

# --- Growth -------------------------------------------------------------------------
const MAX_LEVEL: int = 3
const DEFAULT_HAPPINESS: int = 60

# --- Happiness / services / pollution / land value -------------------------------
## Coverage bitmask bits (CityState.coverage layer).
enum Cover { POLICE = 1, FIRE = 2, CLINIC = 4, SCHOOL = 8, PARK = 16 }
const SERVICE_COVER: Dictionary = {
	BType.POLICE: Cover.POLICE, BType.FIRE: Cover.FIRE, BType.CLINIC: Cover.CLINIC,
	BType.SCHOOL: Cover.SCHOOL, BType.PARK: Cover.PARK,
}
const SERVICE_RADIUS: Dictionary = {
	BType.POLICE: 12, BType.FIRE: 12, BType.CLINIC: 10, BType.SCHOOL: 10, BType.PARK: 6,
}
const HAPPINESS_BASE: int = 50
const HAPPINESS_NO_POWER: int = 25
const HAPPINESS_NO_WATER: int = 10

# --- Economy (monthly) ---------------------------------------------------------------
const UPKEEP: Dictionary = {
	BType.POWER_PLANT: 300, BType.WATER_PUMP: 200, BType.POLICE: 150, BType.FIRE: 150,
	BType.CLINIC: 200, BType.SCHOOL: 250, BType.PARK: 30,
}

# --- Utilities ---------------------------------------------------------------
const POWER_PLANT_CAPACITY: int = 400
## Grown buildings use (base × level); placeables use a flat amount.
const POWER_USE_GROWN: Dictionary = { BType.RES: 3, BType.COM: 5, BType.IND: 8 }

static func footprint(btype: int) -> Vector2i:
	return FOOTPRINT.get(btype, Vector2i(1, 1))

static func is_grown(btype: int) -> bool:
	return btype == BType.RES or btype == BType.COM or btype == BType.IND
