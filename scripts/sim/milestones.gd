class_name Milestones
extends RefCounted
## Population milestones → permanent unlocks stored in state.unlocked.

## Unlock id needed for a btype ("" = always available).
static func unlock_key(btype: int) -> String:
	return Defs.BTYPE_UNLOCK.get(btype, "")

static func is_unlocked(state: CityState, btype: int) -> bool:
	var k := unlock_key(btype)
	return k == "" or state.unlocked.has(k)

## Population needed to unlock a btype (0 if always available).
static func required_pop(btype: int) -> int:
	var k := unlock_key(btype)
	if k == "":
		return 0
	for m in Defs.MILESTONES:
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
	for i in range(lvl + 1, Defs.MILESTONES.size()):
		var m: Dictionary = Defs.MILESTONES[i]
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
	for k in Defs.BTYPE_UNLOCK.values():
		if not state.unlocked.has(k):
			state.unlocked.append(k)
