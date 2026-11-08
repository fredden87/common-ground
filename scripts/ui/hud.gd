extends PanelContainer
## Top bar: money, population, date, game speed and RCI demand.

signal budget_pressed

const COL_MONEY := Color("8fe39a")
const COL_DEBT := Color("ff8a7a")
const MONTHS: Array[String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var session: Node = null  ## tests inject their own before adding to the tree

var _money: Label
var _population: Label
var _date: Label
var _rci: RciBars
var _speed_buttons: Dictionary = {}

func _ready() -> void:
	_money = %Money
	_population = %Population
	_date = %Date
	_rci = %Rci
	_speed_buttons = {0: %Pause, 1: %Speed1, 2: %Speed2, 4: %Speed4}
	if session == null:
		session = GameSession
	session.stats_changed.connect(refresh)
	session.city_changed.connect(refresh)
	for speed: int in _speed_buttons:
		var button: Button = _speed_buttons[speed]
		button.pressed.connect(_on_speed_pressed.bind(speed))
	%Budget.pressed.connect(budget_pressed.emit)
	refresh()

func _on_speed_pressed(speed: int) -> void:
	session.submit({"type": Commands.SET_SPEED, "speed": speed})

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		session.toggle_pause()

func refresh() -> void:
	if not session.has_city():
		return
	var state: CityState = session.state
	_money.text = format_money(state.money)
	_money.add_theme_color_override("font_color", COL_DEBT if state.money < 0 else COL_MONEY)
	_population.text = format_number(int(state.stats.get("population", 0)))
	_date.text = format_date(state)
	_rci.set_values(float(state.stats.get("demand_r", 0.0)), float(state.stats.get("demand_c", 0.0)),
		float(state.stats.get("demand_i", 0.0)))
	for speed: int in _speed_buttons:
		(_speed_buttons[speed] as Button).set_pressed_no_signal(speed == state.speed)

# --- Text (unit-tested) ----------------------------------------------------------------
static func format_number(n: int) -> String:
	var digits := str(absi(n))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return "-" + out if n < 0 else out

static func format_money(n: int) -> String:
	return ("-$" if n < 0 else "$") + format_number(absi(n))

static func format_date(state: CityState) -> String:
	return format_day(state.day)

static func format_day(day: int) -> String:
	var per_year: int = Defs.DAYS_PER_MONTH * Defs.MONTHS_PER_YEAR
	var month: int = (day / Defs.DAYS_PER_MONTH) % Defs.MONTHS_PER_YEAR
	return "%s %d, Year %d" % [MONTHS[month], day % Defs.DAYS_PER_MONTH + 1, day / per_year + 1]
