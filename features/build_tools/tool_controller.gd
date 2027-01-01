class_name ToolController
extends Node
## The active tool and its drag gesture. Turns input into commands for GameSession.
## LMB: drag (or click, for placing). Esc / RMB tap: cancel the drag, then the tool.
## Hotkeys 1–9 pick the common tools; the toolbar (3.3) reaches the rest via set_tool().

signal tool_changed(tool: int, btype: int)
signal drag_changed  ## drag started, moved or ended: previews should refresh
signal inspect_requested(tile: Vector2i)  ## clicked the map with no tool active

enum Tool { NONE, ROAD, ZONE_R, ZONE_C, ZONE_I, DEZONE, BULLDOZE, POWER_LINE, PLACE }

const NO_TILE := Vector2i(-1, -1)
const RMB_TAP_PIXELS: float = 4.0  ## more travel than this is a camera pan, not a cancel

const HOTKEYS: Dictionary = {
	KEY_1: [Tool.ROAD, 0], KEY_2: [Tool.ZONE_R, 0], KEY_3: [Tool.ZONE_C, 0], KEY_4: [Tool.ZONE_I, 0],
	KEY_5: [Tool.DEZONE, 0], KEY_6: [Tool.BULLDOZE, 0], KEY_7: [Tool.POWER_LINE, 0],
	KEY_8: [Tool.PLACE, Defs.BType.POWER_PLANT], KEY_9: [Tool.PLACE, Defs.BType.WATER_PUMP],
}

## Set by _ready in the game; tests inject their own session.
var session: Node = null
var tool: int = Tool.NONE
var btype: int = Defs.BType.NONE
var hover: Vector2i = NO_TILE
var drag_start: Vector2i = NO_TILE
var drag_end: Vector2i = NO_TILE
var _rmb_travel: float = 0.0

func _ready() -> void:
	if session == null:
		session = GameSession
	var picker: TilePicker = get_node("../TilePicker")
	picker.hovered_changed.connect(set_hover)
	var terrain: TerrainView = get_node("../TerrainView")
	tool_changed.connect(func(t: int, _b: int) -> void: terrain.set_grid_visible(t != Tool.NONE))

func is_dragging() -> bool:
	return drag_start != NO_TILE

func set_tool(new_tool: int, new_btype: int = Defs.BType.NONE) -> void:
	cancel_drag()
	if new_tool == tool and new_btype == btype:
		return
	tool = new_tool
	btype = new_btype
	tool_changed.emit(tool, btype)

func cancel_drag() -> void:
	if is_dragging():
		drag_start = NO_TILE
		drag_end = NO_TILE
		drag_changed.emit()

## Esc / RMB tap: one step back.
func cancel() -> void:
	if is_dragging():
		cancel_drag()
	else:
		set_tool(Tool.NONE)

func set_hover(tile: Vector2i) -> void:
	hover = tile
	if is_dragging() and tile != NO_TILE and tile != drag_end:
		drag_end = tile  # leaving the map keeps the last valid end point
		drag_changed.emit()

func press() -> void:
	if hover == NO_TILE:
		return
	if tool == Tool.NONE:
		inspect_requested.emit(hover)
		return
	if tool == Tool.PLACE:
		session.submit(command_for(tool, btype, hover, hover))
		return
	drag_start = hover
	drag_end = hover
	drag_changed.emit()

func release() -> void:
	if not is_dragging():
		return
	var cmd := current_command()
	drag_start = NO_TILE
	drag_end = NO_TILE
	drag_changed.emit()
	session.submit(cmd)

## Command the current gesture would submit ({} if none); also feeds previews.
func current_command() -> Dictionary:
	if tool == Tool.PLACE:
		return {} if hover == NO_TILE else command_for(tool, btype, hover, hover)
	if is_dragging():
		return command_for(tool, btype, drag_start, drag_end)
	return {}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if tool != Tool.NONE:
				cancel()
				get_viewport().set_input_as_handled()
		elif HOTKEYS.has(event.keycode):
			set_tool(HOTKEYS[event.keycode][0], HOTKEYS[event.keycode][1])
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press()
			else:
				release()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_rmb_travel = 0.0
			elif _rmb_travel <= RMB_TAP_PIXELS:
				cancel()
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_rmb_travel += event.relative.length()

# --- Pure mapping (unit-tested) --------------------------------------------------------
## Top-left tile that centres a footprint on `tile`.
static func placement_origin(tile: Vector2i, b: int) -> Vector2i:
	var fp := Defs.footprint(b)
	return tile - Vector2i((fp.x - 1) / 2, (fp.y - 1) / 2)

static func command_for(t: int, b: int, a: Vector2i, e: Vector2i) -> Dictionary:
	var r := CommandUtil.rect_from_corners(a, e)
	var rect := {"x": r.position.x, "y": r.position.y, "w": r.size.x, "h": r.size.y}
	match t:
		Tool.ROAD, Tool.POWER_LINE:
			# The L's long leg comes first, so it follows the direction of the drag.
			return {"type": Commands.ROAD_LINE if t == Tool.ROAD else Commands.POWER_LINE,
				"ax": a.x, "ay": a.y, "bx": e.x, "by": e.y,
				"vertical_first": absi(e.y - a.y) > absi(e.x - a.x)}
		Tool.ZONE_R, Tool.ZONE_C, Tool.ZONE_I:
			var z: int = {Tool.ZONE_R: Defs.Zone.R, Tool.ZONE_C: Defs.Zone.C, Tool.ZONE_I: Defs.Zone.I}[t]
			rect["type"] = Commands.ZONE_RECT
			rect["zone"] = z
			return rect
		Tool.DEZONE:
			rect["type"] = Commands.DEZONE_RECT
			return rect
		Tool.BULLDOZE:
			rect["type"] = Commands.BULLDOZE_RECT
			return rect
		Tool.PLACE:
			var o := placement_origin(a, b)
			return {"type": Commands.PLACE_BUILDING, "btype": b, "x": o.x, "y": o.y}
	return {}
