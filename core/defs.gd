class_name Defs
extends RefCounted
## Game-wide constants. No magic numbers elsewhere in sim code.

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
const DEFAULT_PORT: int = 7777
const PROTOCOL_VERSION: int = 1  ## bump when peers of different builds can't play together
const MAX_PLAYERS: int = 4
const MAX_CLIENTS: int = MAX_PLAYERS - 1  ## the host is a player too
const PLAYER_COLORS: Array[Color] = [
	Color("e8604c"), Color("f0b43c"), Color("4cc38a"), Color("46a6e8"), Color("9a78e6"), Color("e873b4"),
]

# --- Growth -------------------------------------------------------------------------
const MAX_LEVEL: int = 3
## Residents (RES) or jobs (COM/IND) per level; index = level.
const GROWN_CAPACITY: Dictionary = {
	BType.RES: [0, 6, 18, 45],
	BType.COM: [0, 4, 12, 30],
	BType.IND: [0, 8, 20, 40],
}
const SPAWN_CAP_BASE: int = 4          ## max new buildings per tick…
const SPAWN_CAP_PER_POP: int = 400     ## …+1 per this many residents
const SPAWN_CAP_MAX: int = 12
const LEVEL_CAP_BASE: int = 2
const LEVEL_CAP_PER_POP: int = 1000
const LEVEL_CAP_MAX: int = 6
const SPAWN_ATTEMPTS_PER_CAP: int = 3  ## random candidate picks per allowed spawn
const SPAWN_CHANCE_MIN: float = 0.15   ## chance = MIN + demand × SCALE
const SPAWN_CHANCE_SCALE: float = 0.7
const LEVEL_CHANCE_SCALE: float = 0.25
const LEVEL_MIN_HAPPINESS: int = 50
const DEFAULT_HAPPINESS: int = 60
const DISTRESS_HAPPINESS: int = 15     ## below this counts as distress
const DISTRESS_DAYS_TO_ABANDON: int = 30
const ABANDONED_DAYS_TO_COLLAPSE: int = 90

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
const COVER_BONUS: Dictionary = {
	Cover.POLICE: 8, Cover.FIRE: 6, Cover.CLINIC: 8, Cover.SCHOOL: 8, Cover.PARK: 10,
}
const HAPPINESS_BASE: int = 50
const HAPPINESS_TAX_PER_POINT: int = 2   ## −2 per tax % above default (+2 per % below)
const HAPPINESS_NO_POWER: int = 25
const HAPPINESS_NO_WATER: int = 10
const POLLUTION_HAPPINESS_DIV: int = 4   ## happiness −= pollution / DIV (halved for IND)
## Pollution emitted at source; falls off linearly to 0 at radius.
const POLLUTION_IND_PER_LEVEL: int = 30
const POLLUTION_IND_RADIUS: int = 6
const POLLUTION_PLANT: int = 120
const POLLUTION_PLANT_RADIUS: int = 9
const LAND_BASE: int = 30
const LAND_PARK_BONUS: int = 25
const LAND_COM_BONUS: int = 3            ## per commercial building within LAND_COM_RADIUS
const LAND_COM_RADIUS: int = 4
const LAND_COM_MAX: int = 15
const LAND_WATER_BONUS: int = 15         ## within LAND_WATER_RADIUS of water
const LAND_WATER_RADIUS: int = 3
const LAND_COVER_BONUS: int = 4          ## per service type covering the tile
const LAND_POLLUTION_DIV: int = 3

# --- Demand ---------------------------------------------------------------------
const WORKER_RATIO: float = 0.6        ## share of residents who want a job
const R_SLACK: float = 40.0            ## spare housing demand before jobs exist
const C_PER_RESIDENT: float = 0.25     ## commercial jobs wanted per resident
const C_PER_IND_JOB: float = 0.15      ## commercial jobs wanted per industrial job
const I_PER_WORKER: float = 0.5        ## industrial jobs wanted per worker
const I_BASE: float = 15.0
const DEMAND_MIN_SCALE: float = 20.0
const TAX_DEMAND_PER_POINT: float = 0.04  ## demand shift per tax % away from default

# --- Milestones -----------------------------------------------------------------------
## Reached by (peak) population; unlocks are permanent. Tools not listed are always open.
const MILESTONES: Array[Dictionary] = [
	{"pop": 100, "name": "Village", "unlocks": ["police", "clinic"]},
	{"pop": 500, "name": "Town", "unlocks": ["fire", "school"]},
	{"pop": 2000, "name": "City", "unlocks": []},
	{"pop": 10000, "name": "Metropolis", "unlocks": []},
]
const BTYPE_UNLOCK: Dictionary = {
	BType.POLICE: "police", BType.CLINIC: "clinic", BType.FIRE: "fire", BType.SCHOOL: "school",
}

# --- Economy (monthly) ---------------------------------------------------------------
const TAXABLE_PER_RESIDENT: int = 20    ## $ taxable income / resident / month
const TAXABLE_PER_JOB: int = 25         ## $ taxable income / job / month
const UPKEEP_ROAD_TILES_PER_DOLLAR: int = 2
const UPKEEP_LINE_TILES_PER_DOLLAR: int = 5
const UPKEEP: Dictionary = {
	BType.POWER_PLANT: 300, BType.WATER_PUMP: 200, BType.POLICE: 150, BType.FIRE: 150,
	BType.CLINIC: 200, BType.SCHOOL: 250, BType.PARK: 30,
}
const HISTORY_MONTHS: int = 24
const BANKRUPT_THRESHOLD: int = -10000
const BANKRUPT_MONTHS: int = 3

# --- Utilities ---------------------------------------------------------------
const POWER_PLANT_CAPACITY: int = 400
const WATER_PUMP_CAPACITY: int = 500
## Grown buildings use (base × level); placeables use a flat amount.
const POWER_USE_GROWN: Dictionary = { BType.RES: 3, BType.COM: 5, BType.IND: 8 }
const WATER_USE_GROWN: Dictionary = { BType.RES: 4, BType.COM: 4, BType.IND: 6 }
const POWER_USE_PLACED: Dictionary = {
	BType.WATER_PUMP: 20, BType.POLICE: 10, BType.FIRE: 10, BType.CLINIC: 12, BType.SCHOOL: 12,
}
const WATER_USE_PLACED: Dictionary = { BType.POLICE: 5, BType.FIRE: 10, BType.CLINIC: 8, BType.SCHOOL: 8 }

static func footprint(btype: int) -> Vector2i:
	return FOOTPRINT.get(btype, Vector2i(1, 1))

static func is_grown(btype: int) -> bool:
	return btype == BType.RES or btype == BType.COM or btype == BType.IND
