shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Material source maps (strict Nearest sampling for crisp HD-2D pixel art)
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_nearest, repeat_enable;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float has_albedo_tex = 1.0;
uniform float has_normal_tex = 0.0;
uniform float normal_scale = 0.85;
uniform float has_roughness_tex = 0.0;
uniform vec4 roughness_channel_mask = vec4(0.0, 1.0, 0.0, 0.0);
uniform float roughness_val = 0.85;
uniform float metallic_val = 0.0;
uniform float use_alpha_scissor = 1.0;
uniform float alpha_scissor_threshold = 0.45;

// Vegetation role:
// 0 = mat_bamboo_stalk, 1 = mat_bamboo_leaves,
// 2 = mat_willow_bark,  3 = mat_willow_leaves,
// 4 = mat_shrub_leaves,
// 5 = evergreen conifer needles (pine/fir),
// 6 = red maple leaves,
// 7 = groundcover herbs/grass/reed/fern/wildflowers,
// 8 = shared foliage library tree/shrub bark
uniform int veg_type = 1;

// Unified global wind field (monotonic phase prevents snaps during transitions)
uniform vec2 wind_dir = vec2(0.88, 0.47);
uniform float wind_strength = 1.0;
uniform float wind_phase = 0.0;
uniform float gust_amount = 0.5;

// Unified season weights: (spring, summer, autumn, winter), sum = 1.0
uniform vec4 season_weights = vec4(0.0, 1.0, 0.0, 0.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_local_y;
varying float v_node_seed;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	v_local_y = VERTEX.y;
	v_node_seed = hash12(floor(NODE_POSITION_WORLD.xz * 2.0) + vec2(3.7, 9.1));

	vec2 wdir = normalize(wind_dir);
	vec2 wperp = vec2(-wdir.y, wdir.x);
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// Nonlinear storm response: gentle & graceful at 1.0x breeze, dramatic howling gale at 2.65x storm!
	float storm_bend = pow(max(wind_strength, 0.05), 1.38);

	if (veg_type == 0 || veg_type == 1) {
		// (a) Bamboo Forest: EXACT bit-for-bit shared primary bend for stalk & leaves
		// Driven solely by local VERTEX.y and NODE_POSITION_WORLD.xz so leaves NEVER detach from stalks!
		float bend_w = pow(clamp(VERTEX.y / 8.0, 0.0, 1.0), 1.85);
		float cluster_proj = dot(NODE_POSITION_WORLD.xz, wdir);
		float cluster_seed = dot(NODE_POSITION_WORLD.xz, vec2(0.37, 0.61));
		float wave_main = sin(wind_phase * 1.45 - cluster_proj * 0.28 + cluster_seed) * 0.58
			+ sin(wind_phase * 2.35 - cluster_proj * 0.48 + cluster_seed * 1.7) * 0.24
			+ cos(wind_phase * 0.68 + cluster_seed * 0.5) * 0.18;

		float lean_bias = (0.34 + 0.42 * gust_amount) * storm_bend;
		float sway_along = (lean_bias + wave_main * 0.32 * storm_bend) * bend_w;
		float sway_cross = sin(wind_phase * 1.92 + cluster_seed * 2.1) * 0.10 * wind_strength * bend_w;

		vec2 world_disp_xz = wdir * (sway_along * 0.52) + wperp * sway_cross;
		float world_drop_y = -0.18 * length(world_disp_xz) * bend_w;
		wp.xyz += vec3(world_disp_xz.x, world_drop_y, world_disp_xz.y);

		// Leaves layer subtle high-frequency local flutter strictly on top of shared stalk bend
		if (veg_type == 1) {
			float leaf_w = smoothstep(0.18, 0.68, clamp(VERTEX.y / 8.0, 0.0, 1.0));
			float fl_p = wind_phase * 5.6 + wp.x * 2.8 + wp.y * 2.1 + wp.z * 2.4;
			float fl1 = sin(fl_p) * 0.022 * wind_strength * leaf_w;
			float fl2 = cos(fl_p * 1.37 + 1.4) * 0.015 * wind_strength * leaf_w;
			float fl_y = sin(fl_p * 1.15) * 0.012 * wind_strength * leaf_w;
			wp.xyz += vec3(wdir.x * fl1 + wperp.x * fl2, fl_y, wdir.y * fl1 + wperp.y * fl2);
		}
	} else if (veg_type == 2 || veg_type == 3) {
		// (b) Weeping Willows: subtle trunk sway coupled seamlessly with curtain hang point
		float ref_y = (veg_type == 2) ? VERTEX.y : (VERTEX.y + clamp(UV.y, 0.0, 1.0) * 2.0);
		float trunk_w = pow(clamp(ref_y / 4.6, 0.0, 1.0), 1.65);
		float tree_seed = dot(NODE_POSITION_WORLD.xz, vec2(0.41, 0.53));
		float trunk_sway = (0.022 + 0.018 * sin(wind_phase * 1.18 + tree_seed)) * storm_bend * trunk_w;
		float trunk_cross = cos(wind_phase * 1.52 + tree_seed) * 0.010 * wind_strength * trunk_w;
		wp.xz += wdir * trunk_sway + wperp * trunk_cross;

		if (veg_type == 3) {
			// glTF flipped UV.y: 0.0 locked at branch attachment, 1.0 at drooping curtain tip
			float strand_w = pow(clamp(UV.y, 0.0, 1.0), 1.45);
			float canopy_proj = dot(wp.xz, wdir);
			float w1 = sin(wind_phase * 2.15 - canopy_proj * 1.15 + wp.y * 0.65);
			float w2 = sin(wind_phase * 3.85 - canopy_proj * 1.95 + dot(wp.xz, wperp) * 1.35);
			float fl = sin(wind_phase * 6.4 + wp.x * 4.2 + wp.z * 3.7) * 0.020;

			float sweep = (0.16 + 0.18 * gust_amount) * storm_bend
				+ (w1 * 0.115 + w2 * 0.048 + fl) * storm_bend;
			float cross_w = cos(wind_phase * 2.55 - canopy_proj * 1.05 + wp.y * 0.8) * 0.065 * wind_strength;
			vec2 strand_xz = (wdir * sweep + wperp * cross_w) * strand_w;
			float lift_y = clamp(length(strand_xz) * 0.28, 0.0, 0.48) * strand_w;
			wp.xyz += vec3(strand_xz.x, lift_y, strand_xz.y);
		}
	} else if (veg_type == 4) {
		// (c) Shrubs: root locked to ground (VERTEX.y == 0), crown sways lively
		float shrub_w = pow(clamp(VERTEX.y / 0.65, 0.0, 1.0), 1.55);
		float s_proj = dot(NODE_POSITION_WORLD.xz, wdir);
		float s_wave = sin(wind_phase * 2.45 - s_proj * 0.78 + wp.x * 2.2) * 0.062
			+ sin(wind_phase * 5.2 + wp.z * 4.1) * 0.020;
		float s_lean = (0.036 + 0.028 * gust_amount) * storm_bend;
		vec2 s_xz = (wdir * (s_lean + s_wave * storm_bend)
			+ wperp * cos(wind_phase * 2.8 + s_proj) * 0.026 * wind_strength) * shrub_w;
		wp.xz += s_xz;
	} else if (veg_type == 5 || veg_type == 6 || veg_type == 8) {
		// (d) Tall trees (pine/fir evergreen, red maple, & coupled tree bark)
		float h_scale = (veg_type == 6) ? 5.2 : 6.2;
		float tree_w = pow(clamp(VERTEX.y / h_scale, 0.0, 1.0), 1.65);
		float t_seed = dot(NODE_POSITION_WORLD.xz, vec2(0.39, 0.57));
		float t_sway = (0.024 + 0.020 * sin(wind_phase * 1.15 + t_seed)) * storm_bend * tree_w;
		float t_cross = cos(wind_phase * 1.48 + t_seed) * 0.012 * wind_strength * tree_w;
		wp.xz += wdir * t_sway + wperp * t_cross;
		// Subtle leaf flutter on canopy tips only (bark veg_type == 8 stays rigid to trunk sway)
		if (veg_type == 5 || veg_type == 6) {
			float fl_amp = (veg_type == 5) ? 0.016 : 0.026;
			float fl_p = wind_phase * 4.2 + wp.x * 2.1 + wp.y * 1.6 + wp.z * 2.3;
			wp.xz += (wdir * sin(fl_p) + wperp * cos(fl_p * 1.31)) * fl_amp * wind_strength * tree_w;
			wp.y += sin(fl_p * 1.17) * (fl_amp * 0.35) * wind_strength * tree_w;
		}
	} else if (veg_type == 7) {
		// (e) Groundcover (wildflowers, tall grass, reed, ferns): root anchored at VERTEX.y == 0
		float gc_w = pow(clamp(VERTEX.y / 0.85, 0.0, 1.0), 1.48);
		float g_proj = dot(NODE_POSITION_WORLD.xz, wdir);
		float g_wave = sin(wind_phase * 2.75 - g_proj * 0.85 + wp.x * 2.5) * 0.072
			+ sin(wind_phase * 5.4 + wp.z * 3.8) * 0.022;
		float g_lean = (0.042 + 0.032 * gust_amount) * storm_bend;
		wp.xz += (wdir * (g_lean + g_wave * storm_bend)
			+ wperp * cos(wind_phase * 3.1 + g_proj) * 0.028 * wind_strength) * gc_w;
	}

	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	vec4 tex = (has_albedo_tex > 0.5) ? texture(albedo_tex, UV) : vec4(1.0);
	float alpha_val = mix(1.0, tex.a * albedo_color.a, use_alpha_scissor);
	ALPHA = alpha_val;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;

	vec3 base_col = tex.rgb * albedo_color.rgb;
	float luma = dot(base_col, vec3(0.299, 0.587, 0.114));

	float w_spring = season_weights.x;
	float w_summer = season_weights.y;
	float w_autumn = season_weights.z;
	float w_winter = season_weights.w;

	// Quantized pixel-art world variation for organic foliage color breakup
	vec3 pix_cell = floor(v_world_pos * 7.5);
	float pix_var = hash13(pix_cell);

	vec3 col_spring = base_col;
	vec3 col_summer = base_col;
	vec3 col_autumn = base_col;
	vec3 col_winter = base_col;

	if (veg_type == 0) {
		// Bamboo stalk: vibrant tender jade in spring, classic emerald in summer/autumn, cool deep winter jade
		col_spring = base_col * vec3(1.04, 1.12, 0.90);
		col_autumn = base_col * vec3(0.96, 1.02, 0.90);
		col_winter = mix(base_col * vec3(0.80, 0.90, 0.94), vec3(luma) * vec3(0.70, 0.84, 0.88), 0.25);
	} else if (veg_type == 1) {
		// Bamboo leaves: ALWAYS evergreen emerald (sharp gold-emerald contrast in autumn!)
		col_spring = base_col * vec3(1.06, 1.16, 0.86);
		col_autumn = base_col * vec3(0.90, 1.04, 0.88);
		col_winter = mix(base_col * vec3(0.76, 0.88, 0.92), vec3(luma) * vec3(0.66, 0.82, 0.86), 0.28);
	} else if (veg_type == 2) {
		// Willow bark: slightly mossy warm spring, rich autumn bark, cool frost-kissed winter bark
		col_spring = base_col * vec3(1.02, 1.05, 0.96);
		col_autumn = base_col * vec3(1.08, 0.96, 0.84);
		col_winter = mix(base_col * vec3(0.84, 0.89, 0.96), vec3(luma * 0.92), 0.24);
	} else if (veg_type == 3) {
		// Willow leaves:
		// Spring = luminous tender chartreuse-green willow shoots
		// Autumn = radiant golden-yellow willow (luminance-remapped to avoid muddy olive!)
		// Winter = frosted silver-jade willow (霜柳)
		vec3 spring_shoot = mix(vec3(0.24, 0.48, 0.14), vec3(0.68, 0.84, 0.30), clamp(luma * 1.75, 0.0, 1.0));
		col_spring = mix(base_col * vec3(1.10, 1.18, 0.72), spring_shoot, 0.48);

		vec3 gold_lo = vec3(0.54, 0.30, 0.06);
		vec3 gold_hi = vec3(1.00, 0.78, 0.18);
		vec3 gold_var = mix(gold_lo, gold_hi, clamp(luma * 1.95 + (pix_var - 0.5) * 0.16, 0.0, 1.0));
		// Subtle warm amber tips along drooping curtains
		gold_var = mix(gold_var, vec3(0.96, 0.56, 0.14), smoothstep(0.65, 1.0, UV.y) * 0.22);
		col_autumn = gold_var;

		vec3 frost_lo = vec3(0.32, 0.42, 0.48);
		vec3 frost_hi = vec3(0.78, 0.86, 0.92);
		col_winter = mix(frost_lo, frost_hi, clamp(luma * 1.85 + (1.0 - UV.y) * 0.28, 0.0, 1.0));
	} else if (veg_type == 4) {
		// Shrub leaves:
		// Spring = bright tender new foliage with subtle petal accents
		// Autumn = vivid crimson maple & warm persimmon orange (per-shrub + pixel variation!)
		// Winter = dark pine-teal frosted shrubs ready for crisp white snow cap
		col_spring = base_col * vec3(1.06, 1.16, 0.82);

		vec3 maple_crimson = mix(vec3(0.32, 0.04, 0.04), vec3(0.88, 0.14, 0.09), clamp(luma * 2.05, 0.0, 1.0));
		vec3 maple_orange  = mix(vec3(0.42, 0.12, 0.03), vec3(0.95, 0.36, 0.08), clamp(luma * 2.05, 0.0, 1.0));
		float red_or_orange = smoothstep(0.28, 0.72, v_node_seed + (pix_var - 0.5) * 0.28);
		col_autumn = mix(maple_crimson, maple_orange, red_or_orange);

		col_winter = mix(base_col * vec3(0.66, 0.80, 0.86), vec3(luma) * vec3(0.64, 0.76, 0.84), 0.42);
	} else if (veg_type == 5) {
		// Evergreen conifers (pine/fir): deep ink-jade all 4 seasons (NEVER turns red in autumn!)
		col_spring = base_col * vec3(1.02, 1.10, 0.94);
		col_autumn = base_col * vec3(0.92, 0.96, 0.98);
		col_winter = mix(base_col * vec3(0.76, 0.88, 0.92), vec3(luma) * vec3(0.68, 0.82, 0.88), 0.26);
	} else if (veg_type == 6) {
		// Red maple: stays rich muted crimson-russet in summer, radiant vermilion in autumn
		col_spring = mix(base_col, base_col * vec3(0.96, 1.08, 0.82), 0.28);
		col_autumn = mix(base_col * vec3(1.16, 0.96, 0.86), vec3(0.84, 0.28, 0.16) * (0.65 + luma * 1.1), 0.32);
		col_winter = mix(base_col * vec3(0.78, 0.74, 0.82), vec3(luma) * vec3(0.72, 0.68, 0.78), 0.36);
	} else if (veg_type == 7) {
		// Groundcover (wildflowers, tall grass, reed, ferns)
		col_spring = base_col * vec3(1.04, 1.10, 0.92);
		col_autumn = mix(base_col, base_col * vec3(1.12, 1.00, 0.80), 0.42);
		col_winter = mix(base_col * vec3(0.76, 0.84, 0.88), vec3(luma) * vec3(0.72, 0.80, 0.86), 0.38);
	} else if (veg_type == 8) {
		// Tree/shrub bark seasonal frost
		col_spring = base_col * vec3(1.02, 1.04, 0.98);
		col_autumn = base_col * vec3(1.05, 0.98, 0.90);
		col_winter = mix(base_col * vec3(0.84, 0.89, 0.95), vec3(luma * 0.92), 0.22);
	}

	vec3 col = col_spring * w_spring + col_summer * w_summer + col_autumn * w_autumn + col_winter * w_winter;

	// Winter pixel snow cap on upward-facing foliage crowns & bamboo/willow canopy tops
	float snow_mask = 0.0;
	if (snow_amount > 0.005) {
		float pix_noise = hash13(floor(v_world_pos * 10.0));
		float n_up = abs(v_world_normal.y);
		if (veg_type == 1) {
			// Bamboo upper canopy snow pockets (abs normal handles double-sided leaf cards cleanly!)
			float crown_bias = smoothstep(3.6, 8.2, v_local_y);
			float up_bias = smoothstep(0.18, 0.65, n_up + crown_bias * 0.42);
			snow_mask = step(0.38 + (1.0 - snow_amount) * 0.40, up_bias * 0.82 + pix_noise * 0.36) * crown_bias;
		} else if (veg_type == 3) {
			// Willow crown top snow cap (UV.y near 0 = upper dome)
			float top_dome = smoothstep(0.64, 0.04, UV.y);
			snow_mask = step(0.38 + (1.0 - snow_amount) * 0.38, top_dome * 0.84 + pix_noise * 0.34) * top_dome;
		} else if (veg_type == 4 || veg_type == 7) {
			// Shrub & groundcover crown snow cap
			float crown_h = smoothstep(0.14, 0.50, v_local_y);
			float up_s = smoothstep(0.24, 0.72, n_up * 0.75 + crown_h * 0.40);
			snow_mask = step(0.36 + (1.0 - snow_amount) * 0.40, up_s * 0.84 + pix_noise * 0.34) * crown_h;
		} else if (veg_type == 5 || veg_type == 6) {
			// Conifer & maple upper-tier snow pockets
			float crown_h = smoothstep(1.4, 4.8, v_local_y);
			float up_t = smoothstep(0.18, 0.65, n_up + crown_h * 0.42);
			snow_mask = step(0.38 + (1.0 - snow_amount) * 0.38, up_t * 0.82 + pix_noise * 0.34) * crown_h;
		} else {
			// Stalk / willow bark light upward frost snow
			snow_mask = step(0.64 + (1.0 - snow_amount) * 0.30, max(v_world_normal.y, 0.0) + pix_noise * 0.20);
		}
		snow_mask *= snow_amount;
		vec3 snow_col = mix(vec3(0.88, 0.93, 0.99), vec3(0.97, 0.99, 1.00), pix_noise);
		col = mix(col, snow_col, clamp(snow_mask * 0.94, 0.0, 0.96));
	}

	// Roughness & rain wetness sheen (restrained on leaf cards so they never develop plastic specular blotches!)
	float rgh = roughness_val;
	if (has_roughness_tex > 0.5) {
		rgh = clamp(dot(texture(roughness_tex, UV), roughness_channel_mask) * roughness_val, 0.05, 1.0);
	}
	float eff_wet = wetness * (1.0 - snow_mask);
	bool is_leaf_card = (veg_type == 1 || veg_type == 3 || veg_type == 4 || veg_type == 5 || veg_type == 6 || veg_type == 7);
	col *= mix(1.0, is_leaf_card ? 0.82 : 0.74, eff_wet);
	rgh = mix(rgh, is_leaf_card ? 0.62 : 0.34, eff_wet);
	rgh = mix(rgh, 0.80, snow_mask);

	if (has_normal_tex > 0.5) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	ALBEDO = col;
	EMISSION = vec3(0.76, 0.86, 0.98) * snow_mask * 0.045;
	ROUGHNESS = rgh;
	METALLIC = metallic_val * (1.0 - snow_mask);
	SPECULAR = mix(0.18, is_leaf_card ? 0.24 : 0.52, eff_wet);
}
