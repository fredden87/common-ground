# layer: sim
class_name Milestones
extends RefCounted
## Population milestones → permanent unlocks stored in state.unlocked.

## Reached by (peak) population; unlocks are permanent. Tools not listed are always open.
const MILESTONES: Array[Dictionary] = [
	{"pop": 100, "name": "Village", "unlocks": ["police", "clinic"]},
	{"pop": 500, "name": "Town", "unlocks": ["fire", "school"]},
	{"pop": 2000, "name": "City", "unlocks": []},
	{"pop": 10000, "name": "Metropolis", "unlocks": []},
]
const BTYPE_UNLOCK: Dictionary = {
	Defs.BType.POLICE: "police", Defs.BType.CLINIC: "clinic", Defs.BType.FIRE: "fire", Defs.BType.SCHOOL: "school",
}

## Unlock id needed for a btype ("" = always available).
static func unlock_key(btype: int) -> String:
	return BTYPE_UNLOCK.get(btype, "")

static func is_unlocked(state: CityState, btype: int) -> bool:
	var k := unlock_key(btype)
	return k == "" or state.unlocked.has(k)

## Population needed to unlock a btype (0 if always available).
static func required_pop(btype: int) -> int:
	var k := unlock_key(btype)
	if k == "":
		return 0
	for m in MILESTONES:
		if (m["unlocks"] as Array).has(k):
			return int(m["pop"])
	return 0

## Index of the highest milestone reached (−1 = none).
static func level(state: CityState) -> int:
	return int(state.stats.get("milestone", -1))

## Check population; apply newly reached milestones. Returns their names in order.
static func update(state: CityState) -> Array[String]:
	var reached: Array[String] = []
	var pop: int = int(state.stats.get("population", 0))
	var lvl := level(state)
	for i in range(lvl + 1, MILESTONES.size()):
		var m: Dictionary = MILESTONES[i]
		if pop < int(m["pop"]):
			break
		for u in m["unlocks"]:
			if not state.unlocked.has(u):
				state.unlocked.append(u)
		state.stats["milestone"] = i
		reached.append(str(m["name"]))
	return reached

## Sandbox / tests: everything open.
static func unlock_all(state: CityState) -> void:
	for k in BTYPE_UNLOCK.values():
		if not state.unlocked.has(k):
			state.unlocked.append(k)
