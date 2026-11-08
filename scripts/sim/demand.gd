class_name Demand
extends RefCounted
## RCI demand in −1..1 from population, jobs and tax rate.
## R grows with available jobs, C with residents & industry, I with workers.

## Sum pop / jobs over buildings → {population, jobs_c, jobs_i}.
static func totals(state: CityState) -> Dictionary:
	var pop := 0
	var jc := 0
	var ji := 0
	for b in state.buildings.values():
		match int(b["type"]):
			Defs.BType.RES:
				pop += int(b["pop"])
			Defs.BType.COM:
				jc += int(b["jobs"])
			Defs.BType.IND:
				ji += int(b["jobs"])
	return {"population": pop, "jobs_c": jc, "jobs_i": ji}

## Pure function of the inputs (easy to test and to reason about).
static func compute_from(pop: int, jobs_c: int, jobs_i: int, tax_rate: int) -> Dictionary:
	var workers: float = pop * Defs.WORKER_RATIO
	var jobs: float = jobs_c + jobs_i
	var r: float = (jobs + Defs.R_SLACK - workers) / maxf(workers, Defs.R_SLACK)
	var want_c: float = pop * Defs.C_PER_RESIDENT + jobs_i * Defs.C_PER_IND_JOB
	var c: float = (want_c - jobs_c) / maxf(want_c, Defs.DEMAND_MIN_SCALE)
	var want_i: float = workers * Defs.I_PER_WORKER + Defs.I_BASE
	var i: float = (want_i - jobs_i) / maxf(want_i, Defs.DEMAND_MIN_SCALE)
	var tax: float = (tax_rate - Defs.DEFAULT_TAX_RATE) * Defs.TAX_DEMAND_PER_POINT
	return {
		"r": clampf(r - tax, -1.0, 1.0),
		"c": clampf(c - tax, -1.0, 1.0),
		"i": clampf(i - tax, -1.0, 1.0),
	}

## Recompute totals + demand and store them in state.stats.
static func update(state: CityState) -> void:
	var t := totals(state)
	state.stats.merge(t, true)
	var d := compute_from(t["population"], t["jobs_c"], t["jobs_i"], state.tax_rate)
	state.stats["demand_r"] = d["r"]
	state.stats["demand_c"] = d["c"]
	state.stats["demand_i"] = d["i"]
