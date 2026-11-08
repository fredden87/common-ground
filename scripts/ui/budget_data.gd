class_name BudgetData
extends RefCounted
## The rows of the budget panel, from Economy's projection for the coming month.

enum Kind { HEADING, ITEM, TOTAL, NET }

## [[label, value text, Kind], ...]
static func rows(est: Dictionary) -> Array:
	var net: int = int(est["income"]) - int(est["expenses"])
	return [
		["Income", "", Kind.HEADING],
		["Residential tax", money(est["tax_res"]), Kind.ITEM],
		["Commercial tax", money(est["tax_com"]), Kind.ITEM],
		["Industrial tax", money(est["tax_ind"]), Kind.ITEM],
		["Total income", money(est["income"]), Kind.TOTAL],
		["Expenses", "", Kind.HEADING],
		["Roads", money(est["upkeep_roads"]), Kind.ITEM],
		["Power", money(est["upkeep_power"]), Kind.ITEM],
		["Water", money(est["upkeep_water"]), Kind.ITEM],
		["Services", money(est["upkeep_services"]), Kind.ITEM],
		["Total expenses", money(est["expenses"]), Kind.TOTAL],
		["Net per month", signed_money(net), Kind.NET],
	]

static func money(v: Variant) -> String:
	var n: int = int(v)
	return ("-$" if n < 0 else "$") + _commas(absi(n))

static func signed_money(n: int) -> String:
	return ("+$" if n > 0 else "-$" if n < 0 else "$") + _commas(absi(n))

static func _commas(n: int) -> String:
	var digits := str(n)
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return out
