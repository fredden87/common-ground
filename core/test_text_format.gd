extends TestCase

func test_number() -> void:
	assert_eq(TextFormat.number(0), "0")
	assert_eq(TextFormat.number(999), "999")
	assert_eq(TextFormat.number(1000), "1,000")
	assert_eq(TextFormat.number(1234567), "1,234,567")
	assert_eq(TextFormat.number(-4500), "-4,500")

func test_money() -> void:
	assert_eq(TextFormat.money(50000), "$50,000")
	assert_eq(TextFormat.money(-1200), "-$1,200")

func test_day() -> void:
	assert_eq(TextFormat.day(0), "Jan 1, Year 1")
	assert_eq(TextFormat.day(30 * 12 + 30 * 2 + 11), "Mar 12, Year 2")
