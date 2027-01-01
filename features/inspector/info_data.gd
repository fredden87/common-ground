class_name InfoData
extends RefCounted
## Turns a building into the text the info panel shows. No nodes, so it's easy to test.

const GROWN_NAMES: Dictionary = {
	Defs.BType.RES: ["House", "Townhouse", "Apartments"],
	Defs.BType.COM: ["Shop", "Office", "Glass tower"],
	Defs.BType.IND: ["Workshop", "Factory", "Heavy industry"],
}
const PLACED_NAMES: Dictionary = {
	Defs.BType.POWER_PLANT: "Power plant", Defs.BType.WATER_PUMP: "Water pump",
	Defs.BType.POLICE: "Police station", Defs.BType.FIRE: "Fire station",
	Defs.BType.CLINIC: "Clinic", Defs.BType.SCHOOL: "School", Defs.BType.PARK: "Park",
}
const ZONE_NAMES: Dictionary = {Defs.BType.RES: "Residential", Defs.BType.COM: "Commercial", Defs.BType.IND: "Industrial"}

static func title(b: Dictionary) -> String:
	var t: int = int(b["type"])
	if Defs.is_grown(t):
		return GROWN_NAMES[t][clampi(int(b["level"]), 1, Defs.MAX_LEVEL) - 1]
	return PLACED_NAMES.get(t, "Building")

static func subtitle(b: Dictionary) -> String:
	var t: int = int(b["type"])
	if not Defs.is_grown(t):
		return "City service" if Defs.SERVICE_COVER.has(t) else "Utility"
	var status := "Abandoned" if int(b["abandoned"]) == 1 else "Level %d of %d" % [int(b["level"]), Defs.MAX_LEVEL]
	return "%s · %s" % [ZONE_NAMES[t], status]

## [[label, value], ...]
static func rows(state: CityState, b: Dictionary) -> Array:
	var t: int = int(b["type"])
	var out: Array = []
	if t == Defs.BType.RES:
		out.append(["Residents", str(int(b["pop"]))])
	elif t == Defs.BType.COM or t == Defs.BType.IND:
		out.append(["Jobs", str(int(b["jobs"]))])
	if Utilities.power_use(b) > 0 or Defs.is_grown(t):
		out.append(["Power", "Connected" if state.grid.is_powered(int(b["x"]), int(b["y"])) else "No power"])
	if Utilities.water_use(b) > 0:
		out.append(["Water", "Connected" if state.grid.is_watered(int(b["x"]), int(b["y"])) else "No water"])
	match t:
		Defs.BType.POWER_PLANT:
			out.append(["City grid", "%d / %d used" % [int(state.stats.get("power_used", 0)), int(state.stats.get("power_capacity", 0))]])
		Defs.BType.WATER_PUMP:
			out.append(["City water", "%d / %d used" % [int(state.stats.get("water_used", 0)), int(state.stats.get("water_capacity", 0))]])
	if Defs.SERVICE_RADIUS.has(t):
		out.append(["Coverage", "%d tiles" % int(Defs.SERVICE_RADIUS[t])])
	if Defs.UPKEEP.has(t):
		out.append(["Upkeep", "$%d / month" % int(Defs.UPKEEP[t])])
	return out

## True when this building has a happiness score worth itemising.
static func has_happiness(b: Dictionary) -> bool:
	return Defs.is_grown(int(b["type"])) and int(b["abandoned"]) == 0

## "+8" / "−12" for a breakdown row.
static func signed(n: int) -> String:
	return "+%d" % n if n > 0 else str(n)
