shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform float alpha_scissor_threshold = 0.45;
uniform float sway_strength = 0.08;
uniform float sway_speed = 1.6;
uniform float phase_offset = 0.0;
uniform vec3 tint_color : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_val = 0.82;

// Unified v6 wind & season uniforms
// foliage_mode: 0 = floating lotus pad, 1 = upright lotus flower/bud, 2 = foreground silhouette bush
uniform int foliage_mode = 0;
uniform vec2 wind_dir = vec2(0.88, 0.47);
uniform float wind_strength = 1.0;
uniform float wind_phase = 0.0;
uniform float gust_amount = 0.5;

uniform vec3 season_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float season_desat : hint_range(0.0, 1.0) = 0.0;
uniform float autumn_maple_amount : hint_range(0.0, 1.0) = 0.0;
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	vec2 wdir = normalize(wind_dir);
	vec2 wperp = vec2(-wdir.y, wdir.x);
	float t = wind_phase * (0.75 + 0.45 * sway_speed);

	if (foliage_mode == 0) {
		// Floating lotus pads: gentle bob & subtle water-surface drift
		float wave = sin(t * 1.15 + wp.x * 1.25 + wp.z * 0.95 + phase_offset);
		float bob = cos(t * 1.40 + wp.x * 1.6 - wp.z * 1.2 + phase_offset) * 0.012 * wind_strength;
		vec2 drift = wdir * (wave * sway_strength * 0.65 * wind_strength);
		wp.xyz += vec3(drift.x, bob, drift.y);
	} else if (foliage_mode == 1) {
		// Upright lotus flowers & buds: bottom rooted (UV.y = 1), top sways (UV.y = 0)
		float sway_w = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.35);
		float wave = sin(t * 1.45 - dot(wp.xz, wdir) * 0.9 + phase_offset);
		float lean = (0.35 + 0.35 * gust_amount) * sway_strength * wind_strength;
		vec2 disp = (wdir * (lean + wave * sway_strength * 1.15 * wind_strength)
			+ wperp * cos(t * 1.85 + wp.x + phase_offset) * sway_strength * 0.45 * wind_strength) * sway_w;
		wp.xz += disp;
	} else {
		// Foreground framing silhouette bushes: bottom rooted (UV.y = 1), top sways lively in wind
		float sway_w = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.35);
		float wave = sin(t * 1.65 - dot(wp.xz, wdir) * 0.65 + phase_offset)
			+ 0.35 * sin(t * 3.4 + wp.x * 2.1);
		float lean = (0.45 + 0.45 * gust_amount) * sway_strength * wind_strength;
		vec2 disp = (wdir * (lean + wave * sway_strength * 1.65 * wind_strength)
			+ wperp * cos(t * 2.1 + wp.z + phase_offset) * sway_strength * 0.55 * wind_strength) * sway_w;
		wp.xz += disp;
	}

	v_world_pos = wp.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	vec4 tex = texture(albedo_tex, UV);
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;

	vec3 col = tex.rgb * tint_color;
	float luma = dot(col, vec3(0.299, 0.587, 0.114));

	// Autumn maple crimson-orange hue remap for foreground framing leaves
	if (autumn_maple_amount > 0.01 && foliage_mode == 2) {
		vec3 fg_maple = mix(vec3(0.20, 0.05, 0.04), vec3(0.68, 0.24, 0.08), clamp(luma * 2.4, 0.0, 1.0));
		col = mix(col, fg_maple, autumn_maple_amount);
	}

	col = mix(col, vec3(luma), season_desat) * season_tint;

	// Winter light pixel frost on upper edge of foreground silhouette bushes
	float snow_m = 0.0;
	if (snow_amount > 0.01 && foliage_mode == 2) {
		float pix_n = hash13(floor(v_world_pos * 12.0));
		float top_e = smoothstep(0.55, 0.08, UV.y);
		snow_m = step(0.52 + (1.0 - snow_amount) * 0.35, top_e * 0.85 + pix_n * 0.30) * top_e * snow_amount * 0.72;
		col = mix(col, vec3(0.84, 0.90, 0.96), snow_m);
	}

	float eff_wet = wetness * (1.0 - snow_m);
	col *= mix(1.0, 0.80, eff_wet);

	ALBEDO = col;
	ROUGHNESS = mix(roughness_val, 0.30, eff_wet);
	SPECULAR = mix(0.15, 0.55, eff_wet);
}
