# layer: sim
class_name Demand
extends RefCounted
## RCI demand in −1..1 from population, jobs and tax rate.
## R grows with available jobs, C with residents & industry, I with workers.

const WORKER_RATIO: float = 0.6        ## share of residents who want a job
const R_SLACK: float = 40.0            ## spare housing demand before jobs exist
const C_PER_RESIDENT: float = 0.25     ## commercial jobs wanted per resident
const C_PER_IND_JOB: float = 0.15      ## commercial jobs wanted per industrial job
const I_PER_WORKER: float = 0.5        ## industrial jobs wanted per worker
const I_BASE: float = 15.0
const DEMAND_MIN_SCALE: float = 20.0
const TAX_DEMAND_PER_POINT: float = 0.04  ## demand shift per tax % away from default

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
	var workers: float = pop * WORKER_RATIO
	var jobs: float = jobs_c + jobs_i
	var r: float = (jobs + R_SLACK - workers) / maxf(workers, R_SLACK)
	var want_c: float = pop * C_PER_RESIDENT + jobs_i * C_PER_IND_JOB
	var c: float = (want_c - jobs_c) / maxf(want_c, DEMAND_MIN_SCALE)
	var want_i: float = workers * I_PER_WORKER + I_BASE
	var i: float = (want_i - jobs_i) / maxf(want_i, DEMAND_MIN_SCALE)
	var tax: float = (tax_rate - Defs.DEFAULT_TAX_RATE) * TAX_DEMAND_PER_POINT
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
