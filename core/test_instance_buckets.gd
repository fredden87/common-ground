extends TestCase

func test_buckets_find_slots() -> void:
	var b := InstanceBuckets.new()
	b.add(1, "k")
	b.add(2, "k")
	assert_eq(b.slot_of(2), 1)
	b.remove(1)
	assert_eq(b.slot_of(2), 0, "swapped into the hole")
	assert_eq(b.slot_of(99), -1)
