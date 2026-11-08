shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
// One translucent rounded tile of a build preview; colour comes from the instance.

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	float corner = 0.22;
	vec2 q = abs(UV - 0.5) * 2.0 - vec2(0.94 - corner);
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - corner;
	float inside = 1.0 - smoothstep(-0.04, 0.0, sd);
	float rim = smoothstep(-0.2, -0.08, sd) * inside;
	ALBEDO = pow(tint.rgb, vec3(2.2));
	ALPHA = (0.58 * inside + 0.38 * rim) * tint.a;
}
