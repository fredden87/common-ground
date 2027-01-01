shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Per-tile heatmap over the ground. Colours in the texture are sRGB; alpha is opacity.

uniform sampler2D tiles : filter_nearest, repeat_disable, source_color;

void fragment() {
	vec4 c = texture(tiles, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
}
