class_name TextFormat
extends RefCounted
## How numbers, money and dates are written in the UI.

const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

static func number(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return "-" + out if n < 0 else out

static func money(n: int) -> String:
	return ("-$" if n < 0 else "$") + number(absi(n))

## "Mar 12, Year 2" for a count of days since the start.
static func day(days: int) -> String:
	var per_year: int = Defs.DAYS_PER_MONTH * Defs.MONTHS_PER_YEAR
	var month: int = (days / Defs.DAYS_PER_MONTH) % Defs.MONTHS_PER_YEAR
	return "%s %d, Year %d" % [MONTHS[month], days % Defs.DAYS_PER_MONTH + 1, days / per_year + 1]
