class_name ColorGrade
extends RefCounted
## Generates the 3D colour-grading LUT: a gentle film curve, cool shadows, warm highlights.
## One palette over everything is most of what makes procedural art look designed.

const LUT_SIZE: int = 17
const SHADOW_TINT := Vector3(-0.012, 0.0, 0.028)
const HIGHLIGHT_TINT := Vector3(0.024, 0.008, -0.026)
const CURVE_STRENGTH: float = 0.34

## The graded output for one input colour (all channels 0..1).
static func grade(c: Color) -> Color:
	var luma: float = c.get_luminance()
	var shadow: float = pow(1.0 - luma, 2.0)
	var light: float = pow(luma, 2.0)
	var tint: Vector3 = SHADOW_TINT * shadow + HIGHLIGHT_TINT * light
	return Color(clampf(_curve(c.r) + tint.x, 0.0, 1.0),
		clampf(_curve(c.g) + tint.y, 0.0, 1.0),
		clampf(_curve(c.b) + tint.z, 0.0, 1.0))

static func _curve(v: float) -> float:
	var s: float = v * v * (3.0 - 2.0 * v)
	return lerpf(v, s, CURVE_STRENGTH)

## LUT for Environment.adjustment_color_correction.
static func texture() -> ImageTexture3D:
	var images: Array[Image] = []
	var n: int = LUT_SIZE
	var top: float = float(n - 1)
	for b in n:
		var data := PackedByteArray()
		data.resize(n * n * 3)
		var i: int = 0
		for g in n:
			for r in n:
				var c := grade(Color(r / top, g / top, b / top))
				data[i] = c.r8
				data[i + 1] = c.g8
				data[i + 2] = c.b8
				i += 3
		images.append(Image.create_from_data(n, n, false, Image.FORMAT_RGB8, data))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_RGB8, n, n, n, false, images)
	return tex
