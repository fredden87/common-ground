# layer: sim
class_name Commands
extends RefCounted
## Player actions. A command is a JSON/RPC-safe Dictionary {type, player_id, ...ints}.
## validate() returns "" when ok, else a human-readable reason.
## apply() assumes validate() passed; mutates state; returns the changed tile rect.

const ROAD_LINE := "road_line"          ## ax, ay, bx, by, [vertical_first]
const BULLDOZE_RECT := "bulldoze_rect"  ## x, y, w, h
const ZONE_RECT := "zone_rect"          ## x, y, w, h, zone (Defs.Zone R/C/I)
const DEZONE_RECT := "dezone_rect"      ## x, y, w, h
const PLACE_BUILDING := "place_building"  ## btype (Defs.BType), x, y (top-left)
const POWER_LINE := "power_line"        ## ax, ay, bx, by, [vertical_first]
const SET_TAX := "set_tax"              ## rate (0..MAX_TAX_RATE) — host-only (net layer)
const SET_SPEED := "set_speed"          ## speed (one of Defs.SPEEDS) — host-only (net layer)

static func validate(state: CityState, cmd: Dictionary) -> String:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return RoadCommand.validate(state, cmd)
		BULLDOZE_RECT:
			return BulldozeCommand.validate(state, cmd)
		ZONE_RECT:
			return CmdZone.validate_zone(state, cmd)
		DEZONE_RECT:
			return CmdZone.validate_dezone(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.validate(state, cmd)
		POWER_LINE:
			return CmdNet.validate(state, cmd)
		SET_TAX:
			var r: int = int(cmd.get("rate", -1))
			return "" if r >= 0 and r <= Defs.MAX_TAX_RATE else "Invalid tax rate"
		SET_SPEED:
			return "" if Defs.SPEEDS.has(int(cmd.get("speed", -1))) else "Invalid speed"
	return "Unknown command"

## Utility networks are recomputed after every command so power/water flags are always
## consistent on every peer.
static func apply(state: CityState, cmd: Dictionary) -> Rect2i:
	var changed := _apply_inner(state, cmd)
	Utilities.recompute(state)
	return changed

static func _apply_inner(state: CityState, cmd: Dictionary) -> Rect2i:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return RoadCommand.apply(state, cmd)
		BULLDOZE_RECT:
			return BulldozeCommand.apply(state, cmd)
		ZONE_RECT:
			return CmdZone.apply_zone(state, cmd)
		DEZONE_RECT:
			return CmdZone.apply_dezone(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.apply(state, cmd)
		POWER_LINE:
			return CmdNet.apply(state, cmd)
		SET_TAX:
			Economy.set_tax_rate(state, int(cmd["rate"]))
		SET_SPEED:
			state.speed = int(cmd["speed"])
	return Rect2i()

## Total $ cost the command would charge right now (for previews and validation).
static func cost(state: CityState, cmd: Dictionary) -> int:
	match str(cmd.get("type", "")):
		ROAD_LINE:
			return RoadCommand.cost(state, cmd)
		BULLDOZE_RECT:
			return BulldozeCommand.cost(state, cmd)
		ZONE_RECT:
			return CmdZone.zone_cost(state, cmd)
		PLACE_BUILDING:
			return CmdBuild.build_cost(state, cmd)
		POWER_LINE:
			return CmdNet.line_cost(state, cmd)
	return 0

## validate + apply in one go; returns the reason on failure ("" on success).
static func try_apply(state: CityState, cmd: Dictionary) -> String:
	var err := validate(state, cmd)
	if err == "":
		apply(state, cmd)
	return err
