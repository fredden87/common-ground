extends PanelContainer
## Taxes, the coming month's budget and the income/expense history. Toggle with B or the HUD.

const COL_GOOD := Color("8fe39a")
const COL_BAD := Color("ff8a7a")
const COL_MUTED := Color(0.65, 0.67, 0.72)
const COL_TEXT := Color(0.95, 0.93, 0.87)
const COLUMNS: int = 2

var session: Node = null  ## tests inject both of these
var hud: Node = null

func _ready() -> void:
	if session == null:
		session = GameSession
	if hud == null:
		hud = get_node("../Hud")
	hud.budget_pressed.connect(toggle)
	session.stats_changed.connect(refresh)
	session.city_changed.connect(refresh)
	%Close.pressed.connect(close)
	var tax: HSlider = %Tax
	tax.min_value = 0
	tax.max_value = Defs.MAX_TAX_RATE
	tax.step = 1
	tax.value_changed.connect(_on_tax_changed)
	visible = false

func toggle() -> void:
	visible = not visible
	refresh()

func close() -> void:
	visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		toggle()

func _on_tax_changed(value: float) -> void:
	session.submit({"type": Commands.SET_TAX, "rate": int(value)})

## Skipped while hidden: this is on the per-tick path.
func refresh() -> void:
	if not visible or not session.has_city():
		return
	var state: CityState = session.state
	(%Tax as HSlider).set_value_no_signal(state.tax_rate)
	%TaxValue.text = "%d%%" % state.tax_rate
	_fill(BudgetData.rows(Economy.estimate(state)))
	(%Chart as BudgetChart).set_data(state.history.get("income", []), state.history.get("expenses", []))
	reset_size()

func _fill(rows: Array) -> void:
	var grid: GridContainer = %Rows
	while grid.get_child_count() < rows.size() * COLUMNS:
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 14)
		if grid.get_child_count() % COLUMNS == 1:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(label)
	for r in rows.size():
		var name_label := grid.get_child(r * COLUMNS) as Label
		var value_label := grid.get_child(r * COLUMNS + 1) as Label
		var kind: int = rows[r][2]
		name_label.text = rows[r][0]
		value_label.text = rows[r][1]
		name_label.add_theme_color_override("font_color", COL_MUTED if kind == BudgetData.Kind.ITEM or kind == BudgetData.Kind.HEADING else COL_TEXT)
		value_label.add_theme_color_override("font_color", _value_color(kind, rows[r][1]))

func _value_color(kind: int, text: String) -> Color:
	if kind == BudgetData.Kind.NET:
		return COL_BAD if text.begins_with("-") else COL_GOOD
	return COL_TEXT
