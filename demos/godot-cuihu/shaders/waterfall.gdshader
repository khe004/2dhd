shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform vec3 water_tint : source_color = vec3(0.48, 0.72, 0.70);
uniform vec3 foam_tint : source_color = vec3(0.90, 0.96, 0.95);
uniform float flow_speed = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 q_uv = floor(UV * vec2(24.0, 48.0)) / vec2(24.0, 48.0);
	float t = TIME * flow_speed;
	float streak1 = noise(vec2(q_uv.x * 12.0, q_uv.y * 5.0 - t * 2.2));
	float streak2 = noise(vec2(q_uv.x * 20.0 + 3.1, q_uv.y * 9.0 - t * 3.1));
	float foam = smoothstep(0.42, 0.82, streak1 * 0.6 + streak2 * 0.55);
	// Stronger splash foam at top & bottom of waterfall
	float plunge = smoothstep(0.68, 1.0, UV.y) + smoothstep(0.22, 0.05, UV.y) * 0.45;
	float top_fade = smoothstep(0.0, 0.14, UV.y);
	float edge_fade = smoothstep(0.0, 0.20, UV.x) * smoothstep(1.0, 0.80, UV.x) * top_fade;
	float alpha = clamp((0.58 + foam * 0.42 + plunge * 0.28) * edge_fade, 0.0, 0.92);

	ALBEDO = mix(water_tint, foam_tint, clamp(foam + plunge * 0.65, 0.0, 1.0));
	EMISSION = foam_tint * clamp(foam * 0.22 + plunge * 0.28, 0.0, 0.45) * top_fade;
	ALPHA = alpha;
	ROUGHNESS = 0.25;
}
