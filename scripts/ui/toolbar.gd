extends PanelContainer
## Bottom toolbar. Builds its buttons from ToolbarData and mirrors the active tool.

var session: Node = null  ## tests inject both of these
var tools: ToolController = null
var buttons: Array[ToolButton] = []
var _unlocked_seen: int = -1

func _ready() -> void:
	if session == null:
		session = GameSession
	if tools == null:
		tools = get_node("../../ToolController")
	var row: HBoxContainer = %Groups
	for group: Dictionary in ToolbarData.groups():
		row.add_child(_make_group(group))
	tools.tool_changed.connect(_on_tool_changed.unbind(2))
	session.stats_changed.connect(_refresh_locks)
	session.city_changed.connect(_refresh_all)
	_refresh_all()

func _make_group(group: Dictionary) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	var title := Label.new()
	title.text = group["title"]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(0.62, 0.65, 0.7))
	box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for item: Dictionary in group["items"]:
		var b := ToolButton.new()
		b.setup(item)
		b.pressed.connect(_on_pressed.bind(b))
		row.add_child(b)
		buttons.append(b)
	box.add_child(row)
	return box

func _on_pressed(b: ToolButton) -> void:
	var t: int = b.item["tool"]
	var bt: int = b.item["btype"]
	if tools.tool == t and tools.btype == bt:
		tools.set_tool(ToolController.Tool.NONE)
	else:
		tools.set_tool(t, bt)
	_on_tool_changed()  # also covers clicking a tool that was already active

func _on_tool_changed() -> void:
	for b in buttons:
		b.set_pressed_no_signal(int(b.item["tool"]) == tools.tool and int(b.item["btype"]) == tools.btype
			and tools.tool != ToolController.Tool.NONE)
		b.queue_redraw()

func _refresh_all() -> void:
	_unlocked_seen = -1
	_refresh_locks()
	_on_tool_changed()

## Runs every tick, so it does nothing unless an unlock actually happened.
func _refresh_locks() -> void:
	if not session.has_city() or session.state.unlocked.size() == _unlocked_seen:
		return
	_unlocked_seen = session.state.unlocked.size()
	for b in buttons:
		var locked := ToolbarData.is_locked(session.state, b.item)
		b.disabled = locked
		b.tooltip_text = ToolbarData.tooltip(b.item, locked)
		b.queue_redraw()
