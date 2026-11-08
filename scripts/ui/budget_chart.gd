class_name BudgetChart
extends Control
## Income and expenses over the last 24 months on one shared axis. Hovering a month shows
## a crosshair and both values. Colours pass the dataviz palette validator against the panel
## surface (dark mode, #1c2129); text stays in neutral inks.

const COL_INCOME := Color("1F9E8F")
const COL_EXPENSES := Color("D0781E")
const COL_GRID := Color(1, 1, 1, 0.09)
const COL_AXIS_TEXT := Color(0.65, 0.67, 0.72)
const COL_TEXT := Color(0.95, 0.93, 0.87)
const COL_RING := Color("1c2129")
const COL_TIP := Color(0.07, 0.08, 0.11, 0.96)
const LEFT: float = 46.0
const TOP: float = 22.0
const RIGHT: float = 10.0
const BOTTOM: float = 6.0
const LINE_WIDTH: float = 2.0
const MARKER_RADIUS: float = 4.0
const SMALL_FONT: int = 11
const DIRECT_LABEL_WIDTH: float = 70.0

var income: Array = []
var expenses: Array = []
var hover: int = -1

func set_data(new_income: Array, new_expenses: Array) -> void:
	income = new_income
	expenses = new_expenses
	if hover >= income.size():
		hover = -1
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := hover_index(event.position.x, income.size(), _plot())
		if h != hover:
			hover = h
			queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and hover != -1:
		hover = -1
		queue_redraw()

func _plot() -> Rect2:
	return Rect2(LEFT, TOP, maxf(size.x - LEFT - RIGHT, 1.0), maxf(size.y - TOP - BOTTOM, 1.0))

func _draw() -> void:
	var font := get_theme_default_font()
	var plot := _plot()
	_legend(font)
	if income.is_empty():
		draw_string(font, plot.position + Vector2(0, plot.size.y * 0.5), "History starts after the first month",
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_AXIS_TEXT)
		return
	var top_value := nice_max(maxf(_largest(income), _largest(expenses)))
	for step in 3:  # 0, half, top
		var value: float = top_value * step / 2.0
		var y: float = point_at(0, 1, value, top_value, plot).y
		draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), COL_GRID, 1.0)
		draw_string(font, Vector2(0.0, y + 4.0), short_money(value), HORIZONTAL_ALIGNMENT_RIGHT, LEFT - 6.0, SMALL_FONT, COL_AXIS_TEXT)
	_series(expenses, top_value, plot, COL_EXPENSES)
	_series(income, top_value, plot, COL_INCOME)
	if hover >= 0:
		_tooltip(font, top_value, plot)
	else:
		_direct_labels(font, top_value, plot)

func _legend(font: Font) -> void:
	var x: float = LEFT
	for entry: Array in [["Income", COL_INCOME], ["Expenses", COL_EXPENSES]]:
		draw_circle(Vector2(x + 4.0, 8.0), 4.0, entry[1], true, -1.0, true)
		draw_string(font, Vector2(x + 13.0, 12.0), entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, COL_TEXT)
		x += 13.0 + font.get_string_size(entry[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 16.0

func _series(values: Array, top_value: float, plot: Rect2, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in values.size():
		pts.append(point_at(i, values.size(), float(values[i]), top_value, plot))
	if pts.size() > 1:
		draw_polyline(pts, col, LINE_WIDTH, true)
	var last_i: int = hover if hover >= 0 and hover < pts.size() else pts.size() - 1
	draw_circle(pts[last_i], MARKER_RADIUS + 2.0, COL_RING, true, -1.0, true)
	draw_circle(pts[last_i], MARKER_RADIUS, col, true, -1.0, true)

## Names each line at its end, the higher line above and the lower below so they can't collide.
func _direct_labels(font: Font, top_value: float, plot: Rect2) -> void:
	var n: int = income.size()
	var income_on_top: bool = float(income[n - 1]) >= float(expenses[n - 1])
	var y_income: float = point_at(n - 1, n, float(income[n - 1]), top_value, plot).y
	var y_expenses: float = point_at(n - 1, n, float(expenses[n - 1]), top_value, plot).y
	var x: float = plot.end.x - DIRECT_LABEL_WIDTH
	draw_string(font, Vector2(x, y_income + (-8.0 if income_on_top else 16.0)), "Income",
		HORIZONTAL_ALIGNMENT_RIGHT, DIRECT_LABEL_WIDTH, SMALL_FONT, COL_AXIS_TEXT)
	draw_string(font, Vector2(x, y_expenses + (16.0 if income_on_top else -8.0)), "Expenses",
		HORIZONTAL_ALIGNMENT_RIGHT, DIRECT_LABEL_WIDTH, SMALL_FONT, COL_AXIS_TEXT)

func _tooltip(font: Font, top_value: float, plot: Rect2) -> void:
	var x: float = point_at(hover, income.size(), 0.0, top_value, plot).x
	draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), Color(1, 1, 1, 0.3), 1.0)
	var lines: Array[String] = [
		"%d mo ago" % (income.size() - 1 - hover) if hover < income.size() - 1 else "Latest",
		"Income  %s" % BudgetData.money(income[hover]),
		"Expenses  %s" % BudgetData.money(expenses[hover]),
	]
	var w: float = 0.0
	for line in lines:
		w = maxf(w, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT).x)
	var box := Rect2(Vector2(tooltip_x(x, w + 14.0, plot), plot.position.y + 2.0), Vector2(w + 14.0, 50.0))
	draw_rect(box, COL_TIP)
	for i in lines.size():
		draw_string(font, box.position + Vector2(7.0, 14.0 + i * 15.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, SMALL_FONT, COL_TEXT)

static func _largest(values: Array) -> float:
	var top: float = 0.0
	for v in values:
		top = maxf(top, float(v))
	return top

# --- Pure maths (unit-tested) ------------------------------------------------------------
## Round axis top: 1, 2 or 5 × a power of ten, at least the value.
static func nice_max(v: float) -> float:
	if v <= 0.0:
		return 100.0
	var mag: float = pow(10.0, floorf(log(v) / log(10.0)))
	for f: float in [1.0, 2.0, 5.0, 10.0]:
		if v <= f * mag * 1.0000001:
			return f * mag
	return 10.0 * mag

static func point_at(i: int, n: int, value: float, top_value: float, plot: Rect2) -> Vector2:
	var t: float = 0.5 if n <= 1 else float(i) / (n - 1)
	return Vector2(plot.position.x + plot.size.x * t, plot.end.y - plot.size.y * clampf(value / top_value, 0.0, 1.0))

## Nearest month to a mouse x, or −1 when outside the plot or there's no data.
static func hover_index(x: float, n: int, plot: Rect2) -> int:
	if n == 0 or x < plot.position.x - 4.0 or x > plot.end.x + 4.0:
		return -1
	if n == 1:
		return 0
	return clampi(roundi((x - plot.position.x) / plot.size.x * (n - 1)), 0, n - 1)

## Keeps the tooltip inside the plot: right of the crosshair unless that would overflow.
static func tooltip_x(x: float, width: float, plot: Rect2) -> float:
	return x - width - 6.0 if x + 6.0 + width > plot.end.x else x + 6.0

static func short_money(v: float) -> String:
	var n: int = roundi(v)
	if n >= 1000000:
		return "$%sM" % String.num(n / 1000000.0, 1).trim_suffix(".0")
	if n >= 1000:
		return "$%sk" % String.num(n / 1000.0, 1).trim_suffix(".0")
	return "$%d" % n
