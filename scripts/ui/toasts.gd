extends VBoxContainer
## Short messages under the top bar. They never take mouse input, so they can't block
## building on the map beneath them.

const LIFETIME: float = 6.0
const FADE: float = 0.5
const MAX_VISIBLE: int = 4
const ACCENTS: Dictionary = {
	Notifier.Kind.INFO: Color("5aa2f0"),
	Notifier.Kind.MILESTONE: Color("f0c542"),
	Notifier.Kind.WARNING: Color("ef5a4c"),
}

var session: Node = null  ## tests inject their own
var notifier := Notifier.new()
var _entries: Array = []  ## [{node, age}], oldest first

func _ready() -> void:
	if session == null:
		session = GameSession
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	session.milestone_reached.connect(_on_milestone)
	session.ticked.connect(_on_tick.unbind(1))
	session.city_changed.connect(_on_city_changed)

func _on_milestone(milestone_name: String) -> void:
	_push(Notifier.milestone_toast(milestone_name))

func _on_tick() -> void:
	for t: Dictionary in notifier.check(session.state):
		_push(t)

func _on_city_changed() -> void:
	notifier = Notifier.new()
	clear()

func count() -> int:
	return _entries.size()

func text_at(i: int) -> String:
	return ((_entries[i]["node"] as Control).get_child(0) as Label).text

func clear() -> void:
	for e: Dictionary in _entries:
		(e["node"] as Node).free()
	_entries.clear()

## Repeating what's already on screen would only push other messages off it.
func _push(t: Dictionary) -> void:
	for e: Dictionary in _entries:
		if ((e["node"] as Control).get_child(0) as Label).text == t["text"]:
			e["age"] = 0.0
			return
	var node := _make(t)
	add_child(node)
	_entries.append({"node": node, "age": 0.0})
	while _entries.size() > MAX_VISIBLE:
		(_entries.pop_front()["node"] as Node).free()

func _make(t: Dictionary) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box := (get_theme_stylebox("panel", "PanelContainer") as StyleBoxFlat).duplicate() as StyleBoxFlat
	box.border_width_left = 5
	box.border_color = ACCENTS[t["kind"]]
	panel.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = t["text"]
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	return panel

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	for i in range(_entries.size() - 1, -1, -1):
		var e: Dictionary = _entries[i]
		e["age"] = float(e["age"]) + delta
		var left: float = LIFETIME - float(e["age"])
		if left <= 0.0:
			(e["node"] as Node).free()
			_entries.remove_at(i)
		else:
			(e["node"] as Control).modulate.a = clampf(left / FADE, 0.0, 1.0)
