shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Layer A: 《逸剑风云决》-style Ground Swirling Fluid Qi Vortex + Activation Burst Shockwave Ring
// High-contrast chromatic fluid vortex engineered for zero white blowout on both snow and dusk planks.

uniform float qi_phase = 0.0;
uniform float aura_strength : hint_range(0.0, 2.0) = 1.0;
uniform float burst_progress : hint_range(0.0, 1.0) = 1.0;
uniform float intensity : hint_range(0.0, 4.0) = 0.92;
uniform float pixel_grain : hint_range(0.0, 1.0) = 0.36;

uniform vec3 core_color : source_color = vec3(0.88, 1.00, 1.00);
uniform vec3 mid_color : source_color = vec3(0.02, 0.80, 1.00);
uniform vec3 outer_color : source_color = vec3(0.01, 0.28, 0.96);

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = rot * p * 2.08 + vec2(13.7, 29.3);
		a *= 0.50;
	}
	return v;
}

void fragment() {
	if (aura_strength <= 0.004 && burst_progress >= 0.995) {
		discard;
	}

	// Subtle HD-2D micro-pixel feel preserving fluid spiral sweep
	vec2 q_uv = (floor(UV * 120.0) + 0.5) / 120.0;
	vec2 uv = mix(UV, q_uv, pixel_grain * 0.45);

	vec2 p = (uv - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 0.99) {
		discard;
	}

	float ang = atan(p.y, p.x);

	// 3-Layer Domain-Warped Polar Fluid Flame Vortex
	float swirl_ang = ang + r * 4.8 - qi_phase * 2.75;
	vec2 swirl_uv = vec2(cos(swirl_ang), sin(swirl_ang)) * (r * 2.55);
	float warp_a = fbm(swirl_uv + vec2(qi_phase * 0.95, -qi_phase * 0.72));
	float warp_b = fbm(swirl_uv * 1.75 + vec2(warp_a * 2.2, -warp_a * 1.8) + vec2(-qi_phase * 1.30, qi_phase * 1.10));

	// High-contrast 5-arm & 8-arm spiral flame filaments with dark gaps between arms for crisp legibility!
	float arm1 = 0.5 + 0.5 * sin(ang * 5.0 + r * 7.8 - qi_phase * 4.3 + warp_a * 3.4);
	float arm2 = 0.5 + 0.5 * sin(ang * 8.0 - r * 5.6 - qi_phase * 5.6 + warp_b * 3.8);
	float spiral_veins = pow(arm1, 2.2) * 0.78 + pow(arm2, 2.6) * 0.48;

	// Torn radial flame shreds licking outward
	vec2 rad_uv = vec2(ang * 2.8, r * 4.0 - qi_phase * 2.25);
	float tear = fbm(rad_uv + vec2(warp_b * 1.9, warp_a * 1.5));
	float micro_px = hash21(floor(UV * 104.0) + floor(qi_phase * 10.0));
	float sparkle = smoothstep(0.84, 0.99, micro_px) * smoothstep(0.90, 0.24, r) * spiral_veins;

	// Jagged flame reach well inside quad bounds (zero square border!)
	float outer_reach = 0.50 + spiral_veins * 0.30 + (tear - 0.38) * 0.32;
	float radial_env = 1.0 - smoothstep(outer_reach * 0.38, min(0.96, outer_reach + 0.14), r);
	radial_env *= (1.0 - smoothstep(0.86, 0.98, r));

	// Compact crisp foot-ring vortex eye (hollow slightly at r=0 so boots stay readable!)
	float inner_ring = exp(-pow((r - 0.23 + (warp_a - 0.5) * 0.05) * 6.8, 2.0)) * (0.70 + 0.48 * spiral_veins);
	float center_glow = exp(-r * r * 18.0) * 0.52;
	float mid_swirl = exp(-pow((r - 0.44 + (warp_b - 0.5) * 0.07) * 4.2, 2.0)) * (0.35 + 0.95 * spiral_veins);
	float outer_licks = smoothstep(0.36, 0.80, tear * 0.62 + spiral_veins * 0.66) * radial_env * smoothstep(0.14, 0.40, r);

	float raw_e = (center_glow + inner_ring * 0.92 + mid_swirl * 0.88 + outer_licks * 0.95 + sparkle * 0.52) * aura_strength;

	// Gentle pixel-stepped flame contour
	float quant_e = floor(raw_e * 12.0 + 0.35) / 12.0;
	float energy = mix(raw_e, quant_e, pixel_grain * 0.30);

	// Soft-compress peak energy so ACES NEVER desaturates saturated flames into a flat white pancake!
	float shaped_e = energy / (1.0 + energy * 0.42);

	// Rich chromatic gradient: deep saturated outer -> electric mid -> crisp narrow bright core veins ONLY
	vec3 col = mix(outer_color, mid_color, smoothstep(0.12, 0.62, energy));
	float hot_vein = smoothstep(0.82, 1.48, energy) * (inner_ring + spiral_veins * 0.55) + sparkle * 0.65;
	col = mix(col, core_color * 1.18, clamp(hot_vein * 0.72, 0.0, 0.78));

	vec3 final_col = col * shaped_e * intensity;
	float final_alpha = clamp(shaped_e * 0.95, 0.0, 1.0);

	// Activation Burst Shockwave Ring (organic turbulent expanding energy wave)
	if (burst_progress < 0.995) {
		float bp = clamp(burst_progress, 0.0, 1.0);
		float ring_r = mix(0.24, 0.90, 1.0 - pow(1.0 - bp, 2.1));
		float ring_w = mix(0.075, 0.042, bp);
		float d_ring = abs(r - ring_r + (warp_a - 0.5) * 0.095 + (warp_b - 0.5) * 0.065);
		float ring_mask = exp(-pow(d_ring / max(ring_w, 0.015), 2.0));
		float ring_fade = (1.0 - smoothstep(0.22, 1.0, bp)) * smoothstep(0.0, 0.06, bp);
		float ring_e = ring_mask * ring_fade * (0.58 + 0.65 * tear + 0.35 * spiral_veins) * 0.98;
		vec3 ring_col = mix(mid_color, core_color * 1.15, smoothstep(0.50, 0.95, ring_mask) * 0.55);
		final_col += ring_col * ring_e;
		final_alpha = max(final_alpha, clamp(ring_e, 0.0, 1.0));
	}

	if (final_alpha <= 0.012) {
		discard;
	}

	ALBEDO = final_col;
	ALPHA = final_alpha;
}
