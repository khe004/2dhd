shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.032, 0.135, 0.125);
uniform vec3 shallow_color : source_color = vec3(0.075, 0.245, 0.205);
uniform vec3 foam_color : source_color = vec3(0.68, 0.82, 0.78);
uniform float wave_speed = 0.55;
uniform float ripple_scale = 2.6;
uniform float pixel_snap = 128.0;
uniform float lantern_reflection_boost = 1.55;

// Light reflection sources in world XZ (3 teahouse lanterns + pier floor lamp + interior door)
uniform vec3 light_pos_0 = vec3(1.05, 3.3, 0.72);
uniform vec3 light_pos_1 = vec3(2.05, 3.1, 1.05);
uniform vec3 light_pos_2 = vec3(6.35, 3.1, 1.05);
uniform vec3 light_pos_3 = vec3(6.02, 1.0, 5.15);
uniform vec3 light_pos_4 = vec3(4.2, 2.2, 0.3);

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float wave_height(vec2 p, float t) {
	// Subtle pixel-quantized ripple field for HD-2D water feel
	vec2 qp = floor(p * 12.0) / 12.0;
	float w1 = sin(qp.x * 2.3 + t * 1.4 + value_noise(qp * 1.2 + t * 0.2) * 2.4) * 0.5;
	float w2 = cos(qp.y * 3.1 - t * 1.1 + qp.x * 1.4) * 0.35;
	float w3 = value_noise(qp * ripple_scale + vec2(t * 0.35, -t * 0.25)) * 0.65;
	return (w1 + w2 + w3) * 0.33;
}

float lantern_column_reflection(vec2 xz, vec3 lpos, float t, float ripple) {
	// Vertical shimmer streak below warm lights toward camera (+Z)
	float dx = abs(xz.x - lpos.x + ripple * 0.32);
	float dz = xz.y - lpos.z;
	if (dz < -0.2 || dz > 11.5) return 0.0;
	float spread = 0.14 + max(0.0, dz) * 0.042;
	float streak = exp(- (dx * dx) / (2.0 * spread * spread));
	float z_fade = smoothstep(-0.1, 0.9, dz) * exp(-max(0.0, dz) * 0.21);
	float shimmer = smoothstep(0.36, 0.80, sin(dz * 8.5 - t * 3.4 + ripple * 5.5) * 0.5 + 0.5);
	return streak * z_fade * (0.42 + 0.85 * shimmer);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float h = wave_height(wp.xz, TIME * wave_speed);
	wp.y += h * 0.025;
	v_world_pos = wp.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 xz = v_world_pos.xz;
	float eps = 0.12;
	float h0 = wave_height(xz, t);
	float hx = wave_height(xz + vec2(eps, 0.0), t);
	float hz = wave_height(xz + vec2(0.0, eps), t);
	vec3 n_world = normalize(vec3((h0 - hx) * 2.2, 1.0, (h0 - hz) * 2.2));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// Distance from stream/shoreline features for subtle shallow-jade & mist tint
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);

	// Subtle stream foam band flowing from waterfall (-6.2, -6.5) under bridge (-3.2, 1.6)
	float stream_dist = abs(xz.x - (-3.3 - clamp(-xz.y * 0.25, 0.0, 2.5)));
	float stream_flow = smoothstep(1.8, 0.2, stream_dist) * smoothstep(2.5, -6.5, xz.y);
	float foam_noise = value_noise(xz * 3.2 + vec2(0.0, -t * 2.2));
	float stream_foam = stream_flow * smoothstep(0.58, 0.85, foam_noise) * 0.45;

	// Base jade-emerald pond color with soft ripple tinting
	vec3 base_col = mix(deep_color, shallow_color, clamp(h0 * 0.65 + 0.32 + stream_flow * 0.35, 0.0, 1.0));
	// Soft sky/mist reflection on Fresnel grazing angle
	vec3 sky_refl = vec3(0.28, 0.42, 0.40);
	base_col = mix(base_col, sky_refl, fresnel * 0.36);
	base_col = mix(base_col, foam_color, stream_foam);

	// Warm lantern & pier lamp golden shimmer reflections
	float refl = 0.0;
	refl += lantern_column_reflection(xz, light_pos_0, t, h0) * 0.65;
	refl += lantern_column_reflection(xz, light_pos_1, t, h0) * 0.90;
	refl += lantern_column_reflection(xz, light_pos_2, t, h0) * 0.80;
	refl += lantern_column_reflection(xz, light_pos_3, t, h0) * 1.25;
	refl += lantern_column_reflection(xz, light_pos_4, t, h0) * 0.50;

	vec3 warm_gold = vec3(1.0, 0.52, 0.14) * refl * lantern_reflection_boost;

	ALBEDO = base_col;
	EMISSION = warm_gold + vec3(0.05, 0.14, 0.12) * stream_foam;
	ROUGHNESS = mix(0.08, 0.28, stream_foam);
	METALLIC = 0.12;
	SPECULAR = 0.85;
}
