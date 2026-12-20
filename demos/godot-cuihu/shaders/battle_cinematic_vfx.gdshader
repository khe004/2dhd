shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// v8.1 Polished Cinematic Martial Arts 3D VFX Shader (Strictly Layer 1, anti-whiteout HDR curve!)
// vfx_mode:
//   0 = Sky-piercing swirling energy pillar (streaky volumetric filaments, zero solid white blob)
//   1 = Wide spinning horizontal shockwave disc / storm ring (crisp razor spiral arcs)
//   2 = Translucent radial expanding energy dome (delicate gossamer Fresnel rim ONLY)
//   3 = Full-screen crisscrossing jagged sword-lightning canopy bolt (razor thin crisp electric web!)
//   4 = Spiraling dragon-pierce flame lance
//   5 = Massive 4.8m dual-layered heavy crescent tidal sword wave

uniform int vfx_mode = 0;
uniform float phase = 0.0;
uniform float progress : hint_range(0.0, 1.0) = 0.45;
uniform float alpha_scale : hint_range(0.0, 2.0) = 1.0;
uniform float intensity : hint_range(0.0, 6.0) = 1.25;
uniform float seed_offset = 0.0;

uniform vec3 core_color : source_color = vec3(1.00, 0.99, 0.96);
uniform vec3 mid_color : source_color = vec3(0.92, 0.24, 0.72);
uniform vec3 outer_color : source_color = vec3(0.55, 0.08, 0.88);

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
		p = rot * p * 2.04 + vec2(11.3, 19.7);
		a *= 0.48;
	}
	return v;
}

void fragment() {
	if (alpha_scale <= 0.004) {
		discard;
	}

	vec3 col = vec3(0.0);
	float alpha = 0.0;

	if (vfx_mode == 0) {
		// MODE 0: Sky-piercing swirling energy pillar (high-contrast vertical flame veins, anti-whiteout!)
		float ang = UV.x * 6.2831853;
		float h = 1.0 - UV.y;
		float swirl = ang + h * 7.8 - phase * 4.8 + seed_offset;
		vec2 p1 = vec2(cos(swirl) * 1.5, sin(swirl) * 1.5 + h * 5.2 - phase * 3.8);
		vec2 p2 = vec2(cos(ang * 2.0 - h * 5.8 + phase * 3.4) * 2.4, h * 9.0 - phase * 6.2);
		float n1 = fbm(p1);
		float n2 = fbm(p2 + vec2(n1 * 1.9, -n1 * 1.5));

		// High-contrast vertical streaks with dark spaces between flame tongues
		float ribs = pow(0.5 + 0.5 * sin(ang * 7.0 + h * 11.0 - phase * 7.4 + n1 * 4.2), 2.4);
		float fine = pow(0.5 + 0.5 * sin(ang * 15.0 - h * 7.0 - phase * 9.5 + n2 * 3.2), 3.0);
		float base_flare = exp(-h * 5.2) * 0.55;
		float vert_env = smoothstep(0.0, 0.04, h) * (1.0 - smoothstep(0.90, 1.0, h));
		float view_fres = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.15);

		float raw_e = (0.14 + ribs * 0.85 + fine * 0.60 + n2 * 0.35 + base_flare) * vert_env * view_fres;
		float shaped = raw_e / (1.0 + raw_e * 0.65);
		float core_hot = smoothstep(0.76, 1.38, raw_e) * view_fres;

		col = mix(outer_color, mid_color, smoothstep(0.14, 0.66, raw_e));
		col = mix(col, core_color * 1.18, clamp(core_hot * 0.82, 0.0, 0.88));
		alpha = clamp(shaped * alpha_scale * 0.92, 0.0, 1.0);
		col *= shaped * intensity * alpha_scale;

	} else if (vfx_mode == 1) {
		// MODE 1: Wide spinning horizontal shockwave disc / sweeping storm arcs (crisp razor spiral bands!)
		vec2 p = (UV - vec2(0.5)) * 2.0;
		float r = length(p);
		if (r > 0.99) discard;
		float ang = atan(p.y, p.x);

		float spin = ang - phase * 7.8 + r * 6.8 + seed_offset;
		vec2 sw_uv = vec2(cos(spin), sin(spin)) * (r * 3.4);
		float n1 = fbm(sw_uv + vec2(phase * 1.8, -phase * 1.4));
		float n2 = fbm(vec2(ang * 4.5, r * 6.5 - phase * 4.5) + n1 * 2.0);

		float blades1 = pow(0.5 + 0.5 * sin(ang * 6.0 + r * 14.0 - phase * 14.0 + n1 * 3.8), 2.8);
		float blades2 = pow(0.5 + 0.5 * sin(ang * 12.0 - r * 9.0 - phase * 18.0 + n2 * 3.2), 3.4);
		float radial_sweep = blades1 * 0.80 + blades2 * 0.62;

		float rim_r = 0.84 + (n1 - 0.5) * 0.14 + blades1 * 0.06;
		float outer_cut = 1.0 - smoothstep(rim_r - 0.22, min(0.98, rim_r + 0.04), r);
		float outer_ring = exp(-pow((r - 0.76 + (n1 - 0.5) * 0.07) * 9.5, 2.0));
		float mid_ring = exp(-pow((r - 0.48 + (n2 - 0.5) * 0.08) * 7.5, 2.0));
		float disc_streaks = smoothstep(0.18, 0.40, r) * outer_cut * (0.16 + 0.95 * radial_sweep) * smoothstep(0.24, 0.78, n2 + radial_sweep * 0.5);

		float raw_e = disc_streaks + outer_ring * 0.92 + mid_ring * 0.65;
		float shaped = raw_e / (1.0 + raw_e * 0.62);
		col = mix(outer_color, mid_color, smoothstep(0.14, 0.65, raw_e));
		float hot = clamp(outer_ring * 0.55 + blades2 * 0.45, 0.0, 0.72);
		col = mix(col, core_color * 1.15, hot);
		alpha = clamp(shaped * alpha_scale * 0.90, 0.0, 1.0);
		col *= shaped * intensity * alpha_scale;

	} else if (vfx_mode == 2) {
		// MODE 2: Ultra-delicate gossamer Fresnel radial energy dome (crisp rim ONLY, transparent center!)
		float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
		float fresnel = pow(1.0 - clamp(ndotv, 0.0, 1.0), 3.4);
		float h = 1.0 - UV.y;
		float ripple = 0.55 + 0.45 * sin(h * 18.0 - phase * 9.0 + UV.x * 12.566);
		float noise = fbm(vec2(UV.x * 7.0 + phase * 0.7, h * 5.0 - phase * 1.6));
		float base_collar = exp(-pow((h - 0.38) * 10.0, 2.0)) * 0.42;

		float raw_e = fresnel * (0.65 + 0.55 * ripple * noise) + base_collar * fresnel;
		float shaped = raw_e / (1.0 + raw_e * 0.80);
		col = mix(outer_color, mid_color, smoothstep(0.12, 0.62, fresnel));
		col = mix(col, core_color * 1.15, clamp(fresnel * 0.72, 0.0, 0.78));
		alpha = clamp(shaped * alpha_scale * 0.52, 0.0, 0.58);
		col *= shaped * intensity * alpha_scale;

	} else if (vfx_mode == 3) {
		// MODE 3: RAZOR-SHARP jagged crisscrossing sword-lightning bolt (Ref 2 紫庭七元剑!)
		float u = UV.x;
		float v = (UV.y - 0.5) * 2.0;
		float t_snap = floor(phase * 18.0 + seed_offset * 7.0) * 0.37;

		// Multi-octave sharp electric zig-zag displacement
		float jag1 = (vnoise(vec2(u * 14.0 + seed_offset * 3.1, t_snap)) - 0.5) * 1.15
			+ (vnoise(vec2(u * 32.0 + seed_offset * 7.3, t_snap + 4.1)) - 0.5) * 0.42;
		float jag2 = (vnoise(vec2(u * 19.0 + seed_offset * 5.7 + 9.2, t_snap + 1.9)) - 0.5) * 1.38
			+ (vnoise(vec2(u * 38.0 + seed_offset * 2.1, t_snap + 6.3)) - 0.5) * 0.36;

		float end_taper = smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.92, 1.0, u));
		float d1 = abs(v - jag1 * 0.62);
		float d2 = abs(v - jag2 * 0.78);

		// Tight electric razor bolt core + crisp violet/magenta plasma corona (dark empty space outside!)
		float core1 = exp(-pow(d1 / 0.048, 2.0));
		float sheath1 = exp(-pow(d1 / 0.18, 2.0)) * 0.72;
		float core2 = exp(-pow(d2 / 0.034, 2.0)) * 0.75;
		float sheath2 = exp(-pow(d2 / 0.13, 2.0)) * 0.48;

		float surge = 0.80 + 0.20 * sin(u * 18.0 - phase * 24.0 + seed_offset * 5.0);
		float core_sum = (core1 + core2) * end_taper * surge;
		float sheath_sum = (sheath1 + sheath2) * end_taper;
		float raw_e = core_sum * 1.35 + sheath_sum * 0.70;
		if (raw_e < 0.03) discard;

		float shaped = raw_e / (1.0 + raw_e * 0.45);
		col = mix(outer_color, mid_color, smoothstep(0.08, 0.52, sheath_sum));
		col = mix(col, core_color * 1.38, clamp(core_sum * 1.15, 0.0, 1.0));
		alpha = clamp(shaped * alpha_scale, 0.0, 1.0);
		col *= shaped * intensity * alpha_scale;

	} else if (vfx_mode == 4) {
		// MODE 4: Dragon Pierce spiraling flame lance
		float ang = UV.x * 6.2831853;
		float z = 1.0 - UV.y;
		float spiral = ang + z * 12.0 - phase * 11.0 + seed_offset;
		float n1 = fbm(vec2(cos(spiral) * 1.8, sin(spiral) * 1.8 + z * 6.5 - phase * 7.5));
		float dragon_coil = pow(0.5 + 0.5 * sin(ang * 3.0 + z * 16.0 - phase * 14.0 + n1 * 3.2), 2.2);
		float tip_bright = smoothstep(0.60, 0.96, z) * 0.75;
		float env = smoothstep(0.0, 0.08, z) * (1.0 - smoothstep(0.95, 1.0, z));
		float view_f = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 0.85);

		float raw_e = (0.24 + dragon_coil * 0.92 + n1 * 0.42 + tip_bright) * env * view_f;
		float shaped = raw_e / (1.0 + raw_e * 0.58);
		col = mix(outer_color, mid_color, smoothstep(0.15, 0.65, raw_e));
		col = mix(col, core_color * 1.25, clamp(smoothstep(0.74, 1.35, raw_e) + tip_bright * 0.5, 0.0, 0.86));
		alpha = clamp(shaped * alpha_scale, 0.0, 1.0);
		col *= shaped * intensity * alpha_scale;

	} else {
		// MODE 5: Massive 4.8m dual-layered heavy crescent tidal sword wave (crisp jade-gold crest!)
		float u = UV.x;
		float v = UV.y;
		float arc_env = pow(sin(clamp(u, 0.0, 1.0) * 3.14159265), 0.45);
		float n1 = fbm(vec2(u * 8.0 - phase * 3.8 + seed_offset, v * 5.0 - phase * 2.2));
		float n2 = fbm(vec2(u * 16.0 - phase * 6.5, v * 9.0 + n1 * 1.8));

		float outer_cut = 1.0 - smoothstep(0.86, 1.0, v);
		float inner_fade = smoothstep(0.06 + (1.0 - arc_env) * 0.25, 0.48, v);
		float cutting_crest = exp(-pow((v - 0.80 + (n1 - 0.5) * 0.07) * 11.0, 2.0)) * arc_env;
		float tidal_streaks = 0.35 + 0.85 * pow(0.5 + 0.5 * sin(v * 24.0 + u * 14.0 - phase * 14.0 + n2 * 3.2), 2.2);

		float body = outer_cut * inner_fade * arc_env * tidal_streaks * (0.48 + 0.65 * n1);
		float raw_e = body + cutting_crest * 1.18;
		float shaped = raw_e / (1.0 + raw_e * 0.62);
		col = mix(outer_color, mid_color, smoothstep(0.12, 0.60, v + n2 * 0.22));
		col = mix(col, core_color * 1.28, clamp(cutting_crest * 0.92, 0.0, 0.92));
		alpha = clamp(shaped * alpha_scale * 0.92, 0.0, 1.0);
		col *= shaped * intensity * alpha_scale;
	}

	if (alpha <= 0.014) {
		discard;
	}
	ALBEDO = col;
	ALPHA = alpha;
}
