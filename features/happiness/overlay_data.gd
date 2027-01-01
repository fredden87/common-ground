class_name OverlayData
extends RefCounted
## Turns a city layer into one RGBA pixel per tile. Pure data, so it can be tested headless.

enum Mode { NONE, POWER, WATER, HAPPINESS, LAND_VALUE, POLLUTION, COVERAGE }

const ALPHA_SOLID: int = 215
const ALPHA_ROAD: int = 150
const ALPHA_FIELD: int = 150
const ON_POWER := Color8(250, 214, 70)
const ON_WATER := Color8(70, 170, 255)
const OFF := Color8(235, 70, 60)
const RED := Color8(226, 70, 58)
const YELLOW := Color8(245, 205, 72)
const GREEN := Color8(84, 205, 110)
const COVER_LOW := Color8(150, 225, 215)
const COVER_HIGH := Color8(10, 130, 150)
const POLLUTION_COLOR := Color8(120, 62, 150)
const POLLUTION_FULL: float = 150.0  ## pollution reading drawn at full strength
const COVER_BITS: int = 5

const LEGENDS: Dictionary = {
	Mode.POWER: "Yellow: powered · Red: no power",
	Mode.WATER: "Blue: has water · Red: no water",
	Mode.HAPPINESS: "Red: unhappy · Green: happy",
	Mode.LAND_VALUE: "Red: cheap · Green: valuable",
	Mode.POLLUTION: "Darker purple: more pollution",
	Mode.COVERAGE: "Darker: more services in reach",
}

static func legend(mode: int) -> String:
	return LEGENDS.get(mode, "")

## Red → yellow → green for t in 0..1.
static func ramp(t: float) -> Color:
	var v: float = clampf(t, 0.0, 1.0)
	return RED.lerp(YELLOW, v * 2.0) if v < 0.5 else YELLOW.lerp(GREEN, (v - 0.5) * 2.0)

## RGBA8 bytes, 4 per tile, row by row.
static func pixels(state: CityState, mode: int) -> PackedByteArray:
	var g := state.grid
	var out := PackedByteArray()
	out.resize(g.size() * 4)
	match mode:
		Mode.POWER, Mode.WATER:
			_utility(state, mode, out)
		Mode.HAPPINESS:
			_happiness(state, out)
		Mode.LAND_VALUE:
			for i in g.size():
				if g.terrain[i] != Defs.Terrain.WATER:
					_put(out, i, ramp(state.land_value[i] / 100.0), ALPHA_FIELD)
		Mode.POLLUTION:
			for i in g.size():
				if state.pollution[i] > 0:
					var strength: float = minf(state.pollution[i] / POLLUTION_FULL, 1.0)
					_put(out, i, POLLUTION_COLOR, int(40.0 + 190.0 * strength))
		Mode.COVERAGE:
			for i in g.size():
				var n := _services_at(state.coverage[i])
				if n > 0:
					_put(out, i, COVER_LOW.lerp(COVER_HIGH, float(n - 1) / (COVER_BITS - 1)), ALPHA_FIELD)
	return out

static func _services_at(bits: int) -> int:
	var n := 0
	for b in COVER_BITS:
		n += (bits >> b) & 1
	return n

static func _put(out: PackedByteArray, tile: int, c: Color, alpha: int) -> void:
	var at: int = tile * 4
	out[at] = c.r8
	out[at + 1] = c.g8
	out[at + 2] = c.b8
	out[at + 3] = alpha

## Buildings that need the utility show on/off solidly; the network shows more faintly.
static func _utility(state: CityState, mode: int, out: PackedByteArray) -> void:
	var g := state.grid
	var layer: PackedByteArray = g.power if mode == Mode.POWER else g.water
	var on: Color = ON_POWER if mode == Mode.POWER else ON_WATER
	var carrier: int = Defs.Net.ROAD
	for i in g.size():
		var net: int = g.net[i]
		if (mode == Mode.POWER and net != Defs.Net.NONE) or net == carrier:
			_put(out, i, on if layer[i] != 0 else OFF, ALPHA_ROAD)
	for b: Dictionary in state.buildings.values():
		var uses: int = Utilities.power_use(b) if mode == Mode.POWER else Utilities.water_use(b)
		if uses <= 0:
			continue
		var live: bool = layer[g.idx(int(b["x"]), int(b["y"]))] != 0
		for y in range(int(b["y"]), int(b["y"]) + int(b["h"])):
			for x in range(int(b["x"]), int(b["x"]) + int(b["w"])):
				_put(out, g.idx(x, y), on if live else OFF, ALPHA_SOLID)

static func _happiness(state: CityState, out: PackedByteArray) -> void:
	var g := state.grid
	for b: Dictionary in state.buildings.values():
		if Defs.is_grown(int(b["type"])):
			_put(out, g.idx(int(b["x"]), int(b["y"])), ramp(int(b["happiness"]) / 100.0), ALPHA_SOLID)
