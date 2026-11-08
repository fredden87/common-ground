class_name ToolIcons
extends RefCounted
## Toolbar icons drawn from primitives. Coordinates are 0..1 inside the icon rect.

static func draw(c: CanvasItem, icon: String, r: Rect2, col: Color) -> void:
	var p := func(x: float, y: float) -> Vector2: return r.position + Vector2(x, y) * r.size
	var poly := func(points: Array) -> void:
		var pts := PackedVector2Array()
		for q: Vector2 in points:
			pts.append(p.call(q.x, q.y))
		c.draw_colored_polygon(pts, col)
	var box := func(x: float, y: float, w: float, h: float) -> void:
		c.draw_rect(Rect2(p.call(x, y), Vector2(w, h) * r.size), col)
	var line := func(a: Vector2, b: Vector2, width: float = 2.5) -> void:
		c.draw_line(p.call(a.x, a.y), p.call(b.x, b.y), col, width, true)
	var disc := func(x: float, y: float, radius: float) -> void:
		c.draw_circle(p.call(x, y), radius * r.size.x, col, true, -1.0, true)
	match icon:
		"road":
			poly.call([Vector2(0.32, 0.05), Vector2(0.45, 0.05), Vector2(0.28, 0.95), Vector2(0.05, 0.95)])
			poly.call([Vector2(0.55, 0.05), Vector2(0.68, 0.05), Vector2(0.95, 0.95), Vector2(0.72, 0.95)])
			for y: float in [0.1, 0.42, 0.74]:
				box.call(0.47, y, 0.06, 0.18)
		"power_line":
			box.call(0.45, 0.1, 0.1, 0.85)
			box.call(0.15, 0.2, 0.7, 0.08)
			box.call(0.25, 0.38, 0.5, 0.07)
			line.call(Vector2(0.5, 0.55), Vector2(0.2, 0.95))
			line.call(Vector2(0.5, 0.55), Vector2(0.8, 0.95))
		"bulldoze":
			poly.call([Vector2(0.04, 0.34), Vector2(0.2, 0.42), Vector2(0.2, 0.74), Vector2(0.04, 0.9)])
			box.call(0.2, 0.54, 0.14, 0.08)
			box.call(0.34, 0.42, 0.6, 0.26)
			box.call(0.52, 0.14, 0.3, 0.26)
			box.call(0.34, 0.74, 0.6, 0.16)
		"zone_r":
			poly.call([Vector2(0.5, 0.1), Vector2(0.95, 0.5), Vector2(0.05, 0.5)])
			box.call(0.18, 0.5, 0.64, 0.4)
		"zone_c":
			box.call(0.1, 0.42, 0.8, 0.5)
			poly.call([Vector2(0.14, 0.12), Vector2(0.86, 0.12), Vector2(0.98, 0.4), Vector2(0.02, 0.4)])
		"zone_i":
			poly.call([Vector2(0.06, 0.92), Vector2(0.06, 0.5), Vector2(0.34, 0.68), Vector2(0.34, 0.5),
				Vector2(0.62, 0.68), Vector2(0.62, 0.12), Vector2(0.8, 0.12), Vector2(0.8, 0.5), Vector2(0.94, 0.5), Vector2(0.94, 0.92)])
		"dezone":
			c.draw_rect(Rect2(p.call(0.15, 0.15), r.size * 0.7), col, false, 2.5)
			line.call(Vector2(0.15, 0.85), Vector2(0.85, 0.15), 3.0)
		"plant":
			poly.call([Vector2(0.1, 0.92), Vector2(0.2, 0.3), Vector2(0.42, 0.3), Vector2(0.52, 0.92)])
			poly.call([Vector2(0.52, 0.92), Vector2(0.6, 0.45), Vector2(0.78, 0.45), Vector2(0.92, 0.92)])
			disc.call(0.36, 0.15, 0.09)
			disc.call(0.5, 0.1, 0.06)
		"pump":
			poly.call([Vector2(0.5, 0.05), Vector2(0.78, 0.55), Vector2(0.22, 0.55)])
			disc.call(0.5, 0.62, 0.3)
		"police":
			poly.call([Vector2(0.5, 0.05), Vector2(0.88, 0.2), Vector2(0.84, 0.6), Vector2(0.5, 0.95), Vector2(0.16, 0.6), Vector2(0.12, 0.2)])
		"fire":
			poly.call([Vector2(0.52, 0.04), Vector2(0.8, 0.45), Vector2(0.82, 0.72), Vector2(0.5, 0.96), Vector2(0.18, 0.72), Vector2(0.24, 0.42), Vector2(0.36, 0.56)])
		"clinic":
			box.call(0.38, 0.1, 0.24, 0.8)
			box.call(0.1, 0.38, 0.8, 0.24)
		"school":
			poly.call([Vector2(0.5, 0.15), Vector2(0.98, 0.4), Vector2(0.5, 0.65), Vector2(0.02, 0.4)])
			poly.call([Vector2(0.22, 0.58), Vector2(0.5, 0.74), Vector2(0.78, 0.58), Vector2(0.78, 0.8), Vector2(0.5, 0.94), Vector2(0.22, 0.8)])
		"park":
			disc.call(0.5, 0.36, 0.3)
			box.call(0.45, 0.55, 0.1, 0.4)
			box.call(0.22, 0.88, 0.56, 0.07)
