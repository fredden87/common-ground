shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Soft rounded outline with a faint fill, used for the hovered tile.

uniform vec4 tint : source_color = vec4(1.0, 0.96, 0.8, 1.0);

void fragment() {
	float corner = 0.25;
	vec2 q = abs(UV - 0.5) * 2.0 - vec2(1.0 - corner);
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;  // <0 inside
	float inside = 1.0 - smoothstep(-0.05, 0.0, sd);
	float rim = smoothstep(-0.16, -0.08, sd) * inside;
	ALBEDO = tint.rgb;
	ALPHA = (0.14 * inside + 0.75 * rim) * tint.a;
}
