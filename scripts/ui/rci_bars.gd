class_name RciBars
extends Control
## Three small demand meters. Bars rise above the centre line for demand and fall below it
## for oversupply.

const COLORS: Array[Color] = [Color("67d67a"), Color("5aa2f0"), Color("f0c542")]
const LETTERS: Array[String] = ["R", "C", "I"]
const TRACK := Color(0.07, 0.08, 0.11, 1.0)
const BAR_WIDTH: float = 10.0
const COLUMN: float = 34.0

var values: Array[float] = [0.0, 0.0, 0.0]

func set_values(r: float, c: float, i: float) -> void:
	values = [clampf(r, -1.0, 1.0), clampf(c, -1.0, 1.0), clampf(i, -1.0, 1.0)]
	queue_redraw()

func _draw() -> void:
	var font := get_theme_default_font()
	var font_size: int = 14
	var mid: float = size.y * 0.5
	for i in 3:
		var x: float = i * COLUMN
		draw_string(font, Vector2(x, mid + font_size * 0.36), LETTERS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLORS[i])
		var bar_x: float = x + 14.0
		draw_rect(Rect2(bar_x, 0.0, BAR_WIDTH, size.y), TRACK)
		var h: float = values[i] * mid
		draw_rect(Rect2(bar_x, mid - maxf(h, 0.0), BAR_WIDTH, absf(h)), COLORS[i])
		draw_rect(Rect2(bar_x - 1.0, mid - 0.5, BAR_WIDTH + 2.0, 1.0), Color(1, 1, 1, 0.45))
