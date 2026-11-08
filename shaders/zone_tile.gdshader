shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Soft rounded tint on zoned-but-empty land; colour comes from the vertices.

uniform float brightness = 1.0;  // unshaded, so the day/night cycle dims it directly

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float corner = 0.3;
	vec2 q = abs(UV - 0.5) * 2.0 - vec2(0.9 - corner);
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float inside = 1.0 - smoothstep(-0.08, 0.0, sd);
	float rim = smoothstep(-0.28, -0.1, sd) * inside;
	ALBEDO = pow(tint.rgb, vec3(2.2)) * brightness;
	ALPHA = (0.3 * inside + 0.4 * rim) * tint.a;
}
