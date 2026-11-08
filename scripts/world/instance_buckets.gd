class_name InstanceBuckets
extends RefCounted
## Tracks which building id sits in which slot of which MultiMesh. Slots stay packed:
## removing swaps the last instance into the hole, so nothing else needs rewriting.

var _slots: Dictionary = {}    ## bucket key -> Array of ids (index = slot)
var _where: Dictionary = {}    ## id -> bucket key

func size() -> int:
	return _where.size()

func has(id: int) -> bool:
	return _where.has(id)

func key_of(id: int) -> Variant:
	return _where.get(id)

func count_in(key: Variant) -> int:
	return (_slots.get(key, []) as Array).size()

func ids_in(key: Variant) -> Array:
	return _slots.get(key, [])

## Which slot id currently occupies; −1 if it isn't tracked.
func slot_of(id: int) -> int:
	if not _where.has(id):
		return -1
	return (_slots[_where[id]] as Array).find(id)

func ids() -> Array:
	return _where.keys()

## Returns the slot the new instance occupies.
func add(id: int, key: Variant) -> int:
	if not _slots.has(key):
		_slots[key] = []
	var bucket: Array = _slots[key]
	bucket.append(id)
	_where[id] = key
	return bucket.size() - 1

## Removes id. Returns {key, slot, moved_id}: moved_id (−1 if none) now lives in `slot`.
func remove(id: int) -> Dictionary:
	var key: Variant = _where[id]
	var bucket: Array = _slots[key]
	var slot: int = bucket.find(id)
	var last: int = bucket.pop_back()
	_where.erase(id)
	if last == id:
		return {"key": key, "slot": slot, "moved_id": -1}
	bucket[slot] = last
	return {"key": key, "slot": slot, "moved_id": last}

func clear() -> void:
	_slots.clear()
	_where.clear()
