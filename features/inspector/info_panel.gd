extends PanelContainer
## Shown when a building is clicked. Follows the live state and closes if the building goes.

const COL_GOOD := Color("8fe39a")
const COL_BAD := Color("ff8a7a")

var session: Node = null  ## tests inject both of these
var tools: ToolController = null
var selected_id: int = 0

func _ready() -> void:
	if session == null:
		session = GameSession
	if tools == null:
		tools = get_node("../../ToolController")
	tools.inspect_requested.connect(inspect)
	session.stats_changed.connect(refresh)
	session.city_changed.connect(close)
	%Close.pressed.connect(close)
	visible = false

func inspect(tile: Vector2i) -> void:
	selected_id = session.state.grid.get_building(tile.x, tile.y)
	refresh()

func close() -> void:
	selected_id = 0
	visible = false

func refresh() -> void:
	if selected_id == 0:
		visible = false
		return
	var b: Dictionary = session.state.buildings.get(selected_id, {})
	if b.is_empty():
		close()
		return
	visible = true
	%Title.text = InfoData.title(b)
	%Subtitle.text = InfoData.subtitle(b)
	_fill(%Rows, InfoData.rows(session.state, b), false)
	var show_mood := InfoData.has_happiness(b)
	%HappinessBox.visible = show_mood
	if show_mood:
		%HappinessBar.value = int(b["happiness"])
		_fill(%Breakdown, _breakdown_rows(b), true)
	reset_size()  # not in a container, so it would otherwise stay at its tallest

func _breakdown_rows(b: Dictionary) -> Array:
	var out: Array = []
	for item: Array in Happiness.breakdown(session.state, b):
		out.append([item[0], InfoData.signed(item[1]), item[1]])
	return out

## Reuses labels from earlier refreshes: this runs on every tick while the panel is open.
func _fill(grid: GridContainer, rows: Array, tinted: bool) -> void:
	while grid.get_child_count() < rows.size() * 2:
		var label := Label.new()
		label.add_theme_font_size_override("font_size", 14)
		if grid.get_child_count() % 2 == 1:
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		else:
			label.add_theme_color_override("font_color", Color(0.65, 0.67, 0.72))
		grid.add_child(label)
	for i in grid.get_child_count():
		(grid.get_child(i) as Label).visible = i < rows.size() * 2
	for r in rows.size():
		(grid.get_child(r * 2) as Label).text = rows[r][0]
		var value := grid.get_child(r * 2 + 1) as Label
		value.text = rows[r][1]
		if tinted:
			value.add_theme_color_override("font_color", COL_GOOD if rows[r][2] > 0 else COL_BAD)
