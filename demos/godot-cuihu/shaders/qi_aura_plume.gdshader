shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Layer B: Billowing Enveloping Qi Plumes (Back Full-Body Flame Curtain + Front Low Ankle Wisps)
// Bold roaring spiritual flames behind shoulders/sleeves + gossamer low ankle wisps in front.

uniform float qi_phase = 0.0;
uniform float aura_strength : hint_range(0.0, 2.0) = 1.0;
uniform float intensity : hint_range(0.0, 4.0) = 1.55;
uniform float billboard_depth_offset = -0.14;
uniform float is_front_wisp : hint_range(0.0, 1.0) = 0.0;

uniform vec3 core_color : source_color = vec3(0.86, 1.00, 1.00);
uniform vec3 mid_color : source_color = vec3(0.02, 0.80, 1.00);
uniform vec3 outer_color : source_color = vec3(0.01, 0.28, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.27);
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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.54;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.05 + vec2(17.3, 9.1);
		a *= 0.48;
	}
	return v;
}

void vertex() {
	vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
	vec3 forward = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, forward));

	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);

	vec4 world_origin = MODEL_MATRIX[3];
	world_origin.xyz += forward * billboard_depth_offset;

	mat4 billboard_model = mat4(
		vec4(right * sx, 0.0),
		vec4(up * sy, 0.0),
		vec4(forward * sz, 0.0),
		world_origin
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard_model;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);
}

void fragment() {
	if (aura_strength <= 0.004) {
		discard;
	}

	float h = 1.0 - UV.y; // 0 at feet, 1 at top tip
	float x = (UV.x - 0.5) * 2.0;

	// Crisp HD-2D micro-pixel grain blended with fluid flames
	vec2 q_uv = (floor(UV * vec2(84.0, 96.0)) + 0.5) / vec2(84.0, 96.0);
	vec2 flow_uv = mix(UV, q_uv, 0.28);

	// Dual mismatched-speed rising domain-warped flame sheets
	float sway = sin(h * 6.2 - qi_phase * 3.8) * 0.10 * h;
	vec2 p1 = vec2((flow_uv.x - 0.5) * 3.0 + sway, h * 2.6 - qi_phase * 1.85);
	vec2 p2 = vec2((flow_uv.x - 0.5) * 5.4 - sway * 1.4, h * 4.6 - qi_phase * 2.95);

	float n1 = fbm(p1);
	float n2 = fbm(p2 + vec2(n1 * 2.0, -n1 * 1.35));
	float wispy = n1 * 0.52 + n2 * 0.48;

	// Wide billowing flame shoulders tapering into roaring rising tongues past the hair bun
	float half_w = mix(0.92, 0.34, pow(h, 0.72)) + (n1 - 0.46) * 0.38;
	if (is_front_wisp > 0.5) {
		half_w = mix(0.84, 0.40, h) + (n2 - 0.5) * 0.22;
	}

	float dx = abs(x + (n2 - 0.5) * 0.20);
	float horiz_mask = 1.0 - smoothstep(half_w * 0.24, half_w, dx);

	float base_fade = smoothstep(0.0, 0.08, h);
	float top_dissolve = smoothstep(h * 0.78 + 0.02, h * 0.78 + 0.36, wispy);
	float top_cap = 1.0 - smoothstep(0.84, 0.99, h);

	float plume = horiz_mask * base_fade * top_dissolve * top_cap;

	if (is_front_wisp > 0.5) {
		float hollow_center = smoothstep(0.22, 0.62, abs(x));
		float streak = smoothstep(0.50, 0.86, n2 * 0.72 + n1 * 0.34);
		plume = plume * streak * hollow_center * (1.0 - smoothstep(0.42, 0.90, h)) * 0.58;
	} else {
		// Roaring back aura framing sleeves, shoulders & crown with vivid billowing flame tongues!
		float flank_boost = 0.85 + 0.65 * smoothstep(0.14, 0.55, abs(x));
		float flame_ridge = smoothstep(0.26, 0.72, wispy);
		plume = plume * (0.55 + 1.05 * flame_ridge) * flank_boost;
	}

	float raw_e = plume * aura_strength;
	if (raw_e <= 0.015) {
		discard;
	}

	float shaped_e = raw_e / (1.0 + raw_e * 0.38);
	vec3 col = mix(outer_color, mid_color, smoothstep(0.08, 0.52, raw_e));
	float inner_hot = smoothstep(0.68, 1.35, raw_e) * (1.0 - h * 0.52);
	col = mix(col, core_color * 1.15, clamp(inner_hot * 0.48, 0.0, 0.48));

	ALBEDO = col * shaped_e * intensity;
	ALPHA = clamp(shaped_e * 0.94, 0.0, 1.0);
}
