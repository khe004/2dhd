shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform sampler2D pebble_albedo : source_color, filter_nearest, repeat_enable;
uniform sampler2D pebble_normal : hint_normal, filter_nearest, repeat_enable;

uniform vec3 shallow_pebble_tint : source_color = vec3(0.30, 0.37, 0.30);
uniform vec3 deep_silt_tint : source_color = vec3(0.035, 0.085, 0.082);
uniform vec3 moss_tint : source_color = vec3(0.11, 0.24, 0.15);
uniform float uv_scale = 0.68;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	vec2 uv_a = wp * uv_scale;
	vec2 uv_b = wp * (uv_scale * 0.45) + vec2(3.7, -2.1);

	vec3 peb_a = texture(pebble_albedo, uv_a).rgb;
	vec3 peb_b = texture(pebble_albedo, uv_b).rgb;
	// Boost wet-pebble tonal contrast so individual dark river stones read clearly in shallow jade water
	vec3 peb_mix = mix(peb_a, peb_b, 0.32);
	peb_mix = pow(clamp(peb_mix, vec3(0.0), vec3(1.0)), vec3(1.25));

	float macro_n = vnoise(wp * 0.48);
	float moss_n = smoothstep(0.40, 0.76, vnoise(wp * 0.80 + vec2(4.2, -1.8)));

	float depth_t = smoothstep(-0.10, -1.15, v_world_pos.y);
	vec3 base_pebble = peb_mix * mix(shallow_pebble_tint, deep_silt_tint, depth_t);
	base_pebble = mix(base_pebble, base_pebble * moss_tint * 2.5, moss_n * (1.0 - depth_t * 0.45) * 0.48);
	base_pebble *= (0.72 + 0.42 * macro_n);

	ALBEDO = base_pebble * COLOR.rgb;
	NORMAL_MAP = texture(pebble_normal, uv_a).rgb;
	NORMAL_MAP_DEPTH = mix(1.05, 0.35, depth_t);
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
	SPECULAR = 0.20;
}
