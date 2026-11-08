class_name ToolbarData
extends RefCounted
## What the toolbar offers. Costs come from Defs, so tooltips can't drift from the rules.

const T := ToolController.Tool
const B := Defs.BType

## Each group: {title, items: [{icon, label, tool, btype, hotkey, cost}]}.
static func groups() -> Array[Dictionary]:
	return [
		{"title": "BUILD", "items": [
			_item("road", "Road", T.ROAD, 0, "1", "$%d per tile" % Defs.COST_ROAD),
			_item("power_line", "Power line", T.POWER_LINE, 0, "7", "$%d per tile" % Defs.COST_POWER_LINE),
			_item("bulldoze", "Bulldoze", T.BULLDOZE, 0, "6", "$%d per tile" % Defs.COST_BULLDOZE),
		]},
		{"title": "ZONES", "items": [
			_item("zone_r", "Residential zone", T.ZONE_R, 0, "2", "$%d per tile" % Defs.COST_ZONE),
			_item("zone_c", "Commercial zone", T.ZONE_C, 0, "3", "$%d per tile" % Defs.COST_ZONE),
			_item("zone_i", "Industrial zone", T.ZONE_I, 0, "4", "$%d per tile" % Defs.COST_ZONE),
			_item("dezone", "Dezone", T.DEZONE, 0, "5", "Free"),
		]},
		{"title": "UTILITIES", "items": [
			_place("plant", "Power plant", B.POWER_PLANT, "8"),
			_place("pump", "Water pump", B.WATER_PUMP, "9"),
		]},
		{"title": "SERVICES", "items": [
			_place("police", "Police station", B.POLICE, ""),
			_place("fire", "Fire station", B.FIRE, ""),
			_place("clinic", "Clinic", B.CLINIC, ""),
			_place("school", "School", B.SCHOOL, ""),
			_place("park", "Park", B.PARK, ""),
		]},
	]

static func _item(icon: String, label: String, tool: int, btype: int, hotkey: String, cost: String) -> Dictionary:
	return {"icon": icon, "label": label, "tool": tool, "btype": btype, "hotkey": hotkey, "cost": cost}

static func _place(icon: String, label: String, btype: int, hotkey: String) -> Dictionary:
	return _item(icon, label, T.PLACE, btype, hotkey, "$%d" % Defs.BUILDING_COST[btype])

static func is_locked(state: CityState, item: Dictionary) -> bool:
	return int(item["tool"]) == T.PLACE and not Milestones.is_unlocked(state, int(item["btype"]))

static func tooltip(item: Dictionary, locked: bool) -> String:
	if locked:
		return "%s\nLocked: reach %d population" % [item["label"], Milestones.required_pop(int(item["btype"]))]
	var text := "%s\n%s" % [item["label"], item["cost"]]
	return text + ("\nHotkey: %s" % item["hotkey"] if item["hotkey"] != "" else "")
