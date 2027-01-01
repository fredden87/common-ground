extends TestCase

func test_rng_deterministic_and_state_roundtrip() -> void:
	var a := Rng.new(123)
	var b := Rng.new(123)
	for i in 50:
		assert_eq(a.range_i(0, 1000), b.range_i(0, 1000))
	var s: int = a.get_state()
	var x: float = a.next_f()
	a.set_state(s)
	assert_eq(a.next_f(), x, "state restore")
	var c := Rng.new(124)
	var same := true
	for i in 10:
		if a.range_i(0, 1 << 30) != c.range_i(0, 1 << 30):
			same = false
	assert_true(not same, "different seeds differ")

func test_shuffle_deterministic() -> void:
	var a: Array = [1, 2, 3, 4, 5, 6, 7, 8]
	var b: Array = a.duplicate()
	Rng.new(9).shuffle(a)
	Rng.new(9).shuffle(b)
	assert_eq(a, b)
	assert_eq(a.size(), 8)

func test_same_seed_identical_map() -> void:
	assert_eq(MapGen.generate(42).checksum(), MapGen.generate(42).checksum())
	assert_true(MapGen.generate(42).checksum() != MapGen.generate(43).checksum())

func test_water_fraction_in_range() -> void:
	for s in 12:
		var f: float = MapGen.water_fraction(MapGen.generate(s * 7919 + 1))
		assert_true(f >= 0.05 and f <= 0.12, "seed %d water %.3f" % [s, f])

func test_trees_present_and_centre_mostly_clear() -> void:
	var g := MapGen.generate(5)
	var trees: int = g.terrain.count(Defs.Terrain.TREES)
	assert_true(trees > g.size() * 0.03, "some trees (%d)" % trees)
	var centre_trees := 0
	for y in range(56, 72):
		for x in range(56, 72):
			if g.get_terrain(x, y) == Defs.Terrain.TREES:
				centre_trees += 1
	assert_true(centre_trees < 40, "centre clear-ish (%d)" % centre_trees)

func test_checksum_changes_on_edit() -> void:
	var g := MapGen.generate(1)
	var before := g.checksum()
	g.set_zone(3, 3, Defs.Zone.R)
	assert_true(g.checksum() != before)

func test_new_city_uses_the_generated_map() -> void:
	var s := MapGen.new_city(42, 48, 40)
	assert_eq(s.seed_value, 42)
	assert_eq(s.grid.checksum(), MapGen.generate(42, 48, 40).checksum())
	assert_eq(s.checksum(), MapGen.new_city(42, 48, 40).checksum(), "same seed, same city")
	assert_true(s.rng_state != MapGen.new_city(43, 48, 40).rng_state, "the seed sets the RNG")
