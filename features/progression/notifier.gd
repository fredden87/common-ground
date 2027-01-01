class_name Notifier
extends RefCounted
## Decides when the city is worth interrupting the player about. Reports a problem when it
## starts, then again only as a reminder, so a lasting problem doesn't flood the screen.

enum Kind { INFO, MILESTONE, WARNING }

const CHECK_EVERY_DAYS: int = 5    ## scanning every building isn't free
const REMIND_AFTER_DAYS: int = 90

var _last_power_warning: int = -1  ## day of the last warning, −1 = no ongoing shortage
var _was_bankrupt: bool = false

## Number of occupied buildings currently without power.
static func unpowered_count(state: CityState) -> int:
	var n := 0
	for b: Dictionary in state.buildings.values():
		if Defs.is_grown(int(b["type"])) and int(b["abandoned"]) == 0 \
				and not state.grid.is_powered(int(b["x"]), int(b["y"])):
			n += 1
	return n

## Call once per tick. Returns [{text, kind}, ...].
func check(state: CityState) -> Array:
	var out: Array = []
	var bankrupt: bool = bool(state.stats.get("bankrupt", false))
	if bankrupt and not _was_bankrupt:
		out.append(toast("The city is bankrupt! Raise taxes or cut services.", Kind.WARNING))
	_was_bankrupt = bankrupt
	if state.day % CHECK_EVERY_DAYS == 0:
		_check_power(state, out)
	return out

func _check_power(state: CityState, out: Array) -> void:
	var n := unpowered_count(state)
	if n == 0:
		_last_power_warning = -1
		return
	if _last_power_warning < 0 or state.day - _last_power_warning >= REMIND_AFTER_DAYS:
		_last_power_warning = state.day
		var noun := "building has" if n == 1 else "buildings have"
		out.append(toast("%d %s no power." % [n, noun], Kind.WARNING))

static func toast(text: String, kind: int) -> Dictionary:
	return {"text": text, "kind": kind}

## "City reached: Town. Unlocked fire, school."
static func milestone_toast(milestone_name: String) -> Dictionary:
	var text := "Milestone reached: %s!" % milestone_name
	for m: Dictionary in Milestones.MILESTONES:
		if m["name"] == milestone_name and not (m["unlocks"] as Array).is_empty():
			text += " Unlocked: %s." % ", ".join(PackedStringArray(m["unlocks"]))
	return toast(text, Kind.MILESTONE)
