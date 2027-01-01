# layer: sim
class_name Economy
extends RefCounted
## Monthly budget: taxes in, upkeep out, 24-month history, bankruptcy warning.

const TAXABLE_PER_RESIDENT: int = 20    ## $ taxable income / resident / month
const TAXABLE_PER_JOB: int = 25         ## $ taxable income / job / month
const UPKEEP_ROAD_TILES_PER_DOLLAR: int = 2
const UPKEEP_LINE_TILES_PER_DOLLAR: int = 5
const HISTORY_MONTHS: int = 24
const BANKRUPT_THRESHOLD: int = -10000
const BANKRUPT_MONTHS: int = 3
const HISTORY_KEYS: Array[String] = ["money", "income", "expenses", "population"]

## Projected budget for one month at the current state (used by UI and by monthly()).
static func estimate(state: CityState) -> Dictionary:
	var pop := 0
	var jobs_c := 0
	var jobs_i := 0
	var upkeep_power := 0
	var upkeep_water := 0
	var upkeep_services := 0
	for b in state.buildings.values():
		var t: int = int(b["type"])
		match t:
			Defs.BType.RES: pop += int(b["pop"])
			Defs.BType.COM: jobs_c += int(b["jobs"])
			Defs.BType.IND: jobs_i += int(b["jobs"])
			Defs.BType.POWER_PLANT: upkeep_power += Defs.UPKEEP[t]
			Defs.BType.WATER_PUMP: upkeep_water += Defs.UPKEEP[t]
			_:
				upkeep_services += Defs.UPKEEP.get(t, 0)
	var roads: int = state.grid.net.count(Defs.Net.ROAD)
	var lines: int = state.grid.net.count(Defs.Net.POWER_LINE)
	var r := state.tax_rate
	var d := {
		"tax_res": pop * TAXABLE_PER_RESIDENT * r / 100,
		"tax_com": jobs_c * TAXABLE_PER_JOB * r / 100,
		"tax_ind": jobs_i * TAXABLE_PER_JOB * r / 100,
		"upkeep_roads": roads / UPKEEP_ROAD_TILES_PER_DOLLAR,
		"upkeep_power": upkeep_power + lines / UPKEEP_LINE_TILES_PER_DOLLAR,
		"upkeep_water": upkeep_water,
		"upkeep_services": upkeep_services,
	}
	d["income"] = int(d["tax_res"]) + int(d["tax_com"]) + int(d["tax_ind"])
	d["expenses"] = int(d["upkeep_roads"]) + int(d["upkeep_power"]) + int(d["upkeep_water"]) \
			+ int(d["upkeep_services"])
	return d

static func is_month_end(state: CityState) -> bool:
	return state.day > 0 and state.day % Defs.DAYS_PER_MONTH == 0

## Apply one month: money += income − expenses, append history, track bankruptcy.
## Returns the budget report (also stored in stats["last_budget"]).
static func monthly(state: CityState) -> Dictionary:
	var rep := estimate(state)
	state.money += int(rep["income"]) - int(rep["expenses"])
	state.stats["last_budget"] = rep
	_push_history(state, "money", state.money)
	_push_history(state, "income", int(rep["income"]))
	_push_history(state, "expenses", int(rep["expenses"]))
	_push_history(state, "population", int(state.stats.get("population", 0)))
	var months: int = int(state.stats.get("bankrupt_months", 0))
	months = months + 1 if state.money < BANKRUPT_THRESHOLD else 0
	state.stats["bankrupt_months"] = months
	state.stats["bankrupt"] = months >= BANKRUPT_MONTHS
	return rep

static func _push_history(state: CityState, key: String, value: int) -> void:
	var arr: Array = state.history.get(key, [])
	arr.append(value)
	while arr.size() > HISTORY_MONTHS:
		arr.pop_front()
	state.history[key] = arr

static func set_tax_rate(state: CityState, rate: int) -> void:
	state.tax_rate = clampi(rate, 0, Defs.MAX_TAX_RATE)
