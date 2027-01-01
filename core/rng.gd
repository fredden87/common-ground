# layer: sim
class_name Rng
extends RefCounted
## Deterministic seeded RNG (PCG32 via RandomNumberGenerator). State is serialisable
## so host snapshots can carry it. Never use global randf()/randi() in sim code.

var _rng := RandomNumberGenerator.new()

func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value

func get_state() -> int:
	return _rng.state

func set_state(s: int) -> void:
	_rng.state = s

## Integer in [lo, hi] inclusive.
func range_i(lo: int, hi: int) -> int:
	return _rng.randi_range(lo, hi)

## Float in [lo, hi).
func range_f(lo: float, hi: float) -> float:
	return _rng.randf_range(lo, hi)

## Float in [0, 1).
func next_f() -> float:
	return _rng.randf()

func chance(p: float) -> bool:
	return _rng.randf() < p

func pick(arr: Array) -> Variant:
	return arr[_rng.randi_range(0, arr.size() - 1)] if not arr.is_empty() else null

## Deterministic Fisher–Yates shuffle in place.
func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var t: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = t
