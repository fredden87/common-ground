class_name DayCycle
extends RefCounted
## The look of each hour, as pure data. Time of day runs 0..1: 0 midnight, 0.25 sunrise,
## 0.5 noon, 0.75 sunset. The sim's calendar races by, so this is a clock of its own.

const START_TIME: float = 0.66          ## golden hour
const SECONDS_PER_DAY: float = 720.0
const MIN_LIGHT_HEIGHT: float = 0.13    ## keeps shadows from stretching across the whole map

const KEYS: Array[Dictionary] = [
	{"t": 0.00, "sun": Color(0.6, 0.7, 1.0), "energy": 0.8, "amb": Color(0.4, 0.5, 0.82), "amb_e": 0.62, "top": Color(0.03, 0.05, 0.14), "hor": Color(0.09, 0.13, 0.26), "fog": Color(0.09, 0.13, 0.24), "night": 1.0},
	{"t": 0.21, "sun": Color(0.6, 0.7, 1.0), "energy": 0.7, "amb": Color(0.42, 0.5, 0.8), "amb_e": 0.6, "top": Color(0.05, 0.08, 0.2), "hor": Color(0.3, 0.26, 0.36), "fog": Color(0.22, 0.22, 0.32), "night": 0.92},
	{"t": 0.25, "sun": Color(1.0, 0.52, 0.3), "energy": 0.03, "amb": Color(0.62, 0.56, 0.68), "amb_e": 0.38, "top": Color(0.16, 0.24, 0.44), "hor": Color(0.96, 0.58, 0.38), "fog": Color(0.86, 0.58, 0.46), "night": 0.55},
	{"t": 0.30, "sun": Color(1.0, 0.68, 0.42), "energy": 1.9, "amb": Color(0.72, 0.68, 0.74), "amb_e": 0.44, "top": Color(0.26, 0.4, 0.64), "hor": Color(0.95, 0.74, 0.56), "fog": Color(0.9, 0.72, 0.58), "night": 0.05},
	{"t": 0.38, "sun": Color(1.0, 0.9, 0.76), "energy": 3.3, "amb": Color(0.68, 0.76, 0.96), "amb_e": 0.5, "top": Color(0.28, 0.48, 0.76), "hor": Color(0.8, 0.82, 0.82), "fog": Color(0.78, 0.82, 0.86), "night": 0.0},
	{"t": 0.50, "sun": Color(1.0, 0.95, 0.86), "energy": 3.7, "amb": Color(0.68, 0.78, 1.0), "amb_e": 0.52, "top": Color(0.25, 0.46, 0.76), "hor": Color(0.78, 0.82, 0.86), "fog": Color(0.78, 0.83, 0.9), "night": 0.0},
	{"t": 0.60, "sun": Color(1.0, 0.9, 0.74), "energy": 3.5, "amb": Color(0.68, 0.74, 0.94), "amb_e": 0.5, "top": Color(0.28, 0.46, 0.72), "hor": Color(0.84, 0.8, 0.72), "fog": Color(0.84, 0.78, 0.7), "night": 0.0},
	{"t": 0.66, "sun": Color(1.0, 0.82, 0.6), "energy": 3.6, "amb": Color(0.66, 0.74, 0.96), "amb_e": 0.56, "top": Color(0.3, 0.42, 0.66), "hor": Color(0.98, 0.78, 0.6), "fog": Color(0.92, 0.78, 0.64), "night": 0.0},
	{"t": 0.71, "sun": Color(1.0, 0.52, 0.26), "energy": 2.0, "amb": Color(0.6, 0.54, 0.74), "amb_e": 0.4, "top": Color(0.24, 0.28, 0.5), "hor": Color(1.0, 0.54, 0.32), "fog": Color(0.92, 0.54, 0.4), "night": 0.22},
	{"t": 0.75, "sun": Color(0.95, 0.38, 0.24), "energy": 0.03, "amb": Color(0.46, 0.44, 0.72), "amb_e": 0.36, "top": Color(0.12, 0.15, 0.34), "hor": Color(0.68, 0.38, 0.36), "fog": Color(0.48, 0.36, 0.42), "night": 0.72},
	{"t": 0.80, "sun": Color(0.6, 0.7, 1.0), "energy": 0.7, "amb": Color(0.4, 0.5, 0.82), "amb_e": 0.6, "top": Color(0.04, 0.07, 0.18), "hor": Color(0.14, 0.17, 0.3), "fog": Color(0.13, 0.16, 0.28), "night": 1.0},
]

## Everything WorldLook needs for time `t`, blended between the two nearest keys.
static func sample(t: float) -> Dictionary:
	var now: float = fposmod(t, 1.0)
	var i: int = KEYS.size() - 1
	while i > 0 and float(KEYS[i]["t"]) > now:
		i -= 1
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[(i + 1) % KEYS.size()]
	var span: float = fposmod(float(b["t"]) - float(a["t"]), 1.0)
	var k: float = fposmod(now - float(a["t"]), 1.0) / span
	k = k * k * (3.0 - 2.0 * k)
	var out: Dictionary = {}
	for key: String in a:
		if key != "t":
			out[key] = lerp(a[key], b[key], k)
	out["to_light"] = to_light(now)
	return out

## Unit vector towards the sun, or towards the moon while the sun is below the horizon.
static func to_light(t: float) -> Vector3:
	var angle: float = (fposmod(t, 1.0) - 0.25) * TAU
	var height: float = sin(angle)
	var across: float = cos(angle)
	if height < 0.0:  # the moon rides the opposite arc
		height = -height
		across = -across
	return Vector3(across, maxf(height * 0.85, MIN_LIGHT_HEIGHT), 0.45).normalized()

## True while the sun is the light in the sky.
static func is_daytime(t: float) -> bool:
	var now: float = fposmod(t, 1.0)
	return now > 0.25 and now < 0.75
