shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// 星外面那层分档的柔光
uniform vec3 star_color : source_color = vec3(1.0, 0.80, 0.36);
uniform float glow : hint_range(0.0, 4.0) = 1.0;
uniform float px_count = 72.0;

void fragment() {
	vec2 p = (floor(UV * px_count) + 0.5) / px_count * 2.0 - 1.0;
	ALBEDO = star_color * floor(pow(clamp(1.0 - length(p) / 0.7, 0.0, 1.0), 2.0) * 7.0) / 7.0 * 0.30 * glow;
}
