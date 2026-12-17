shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform float alpha_scissor_threshold = 0.45;
uniform float sway_strength = 0.08;
uniform float sway_speed = 1.6;
uniform float phase_offset = 0.0;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val = 0.82;

void vertex() {
	// Sway increases toward bottom of drooping curtains (UV.y -> 1.0) or top of upright plants
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float sway_weight = clamp(UV.y, 0.0, 1.0);
	float wave = sin(TIME * sway_speed + wp.x * 0.9 + wp.z * 0.7 + phase_offset);
	VERTEX.x += wave * sway_strength * sway_weight;
	VERTEX.z += cos(TIME * sway_speed * 0.8 + wp.x + phase_offset) * sway_strength * 0.5 * sway_weight;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	ALBEDO = tex.rgb * tint_color;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.15;
}
