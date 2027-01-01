class_name UiScale
extends RefCounted
## The UI scale setting: every Control is scaled through the window's content scale.

const MIN_SCALE: float = 0.75
const MAX_SCALE: float = 2.0

static func clamped(value: float) -> float:
	return clampf(value, MIN_SCALE, MAX_SCALE)

static func apply(window: Window, value: float) -> void:
	window.content_scale_factor = clamped(value)
