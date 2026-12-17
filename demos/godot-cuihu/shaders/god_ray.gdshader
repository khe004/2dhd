shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec3 ray_color : source_color = vec3(1.0, 0.88, 0.58);
uniform float intensity = 0.22;
uniform float speed = 0.35;

void fragment() {
	// Smooth soft ribbon across width (UV.x) and fade out along length (UV.y)
	float edge_x = sin(UV.x * 3.14159265);
	edge_x = pow(max(edge_x, 0.0), 1.8);
	float fade_y = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.25, UV.y);
	float streak = 0.65 + 0.35 * sin(UV.x * 18.0 + TIME * speed) * cos(UV.x * 9.0 - TIME * speed * 0.6);
	float alpha = edge_x * fade_y * streak * intensity;
	ALBEDO = ray_color * alpha;
	ALPHA = alpha;
}
