shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D reflection_tex : source_color, repeat_disable, filter_linear;

// Rich emerald-jade to deep ink-teal palette (sRGB via source_color)
uniform vec3 shallow_color : source_color = vec3(0.068, 0.245, 0.208);
uniform vec3 deep_color : source_color = vec3(0.014, 0.068, 0.074);
uniform vec3 foam_color : source_color = vec3(0.78, 0.90, 0.87);
uniform vec3 sky_fallback_color : source_color = vec3(0.18, 0.30, 0.29);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.80);
uniform vec3 sun_dir_world = vec3(-0.45, 0.71, -0.54);

// Optical & animation parameters
uniform float dusk_amount : hint_range(0.0, 1.0) = 0.0;
uniform float reflection_enabled : hint_range(0.0, 1.0) = 1.0;
uniform float wave_speed = 0.48;
uniform float normal_strength = 0.165;
uniform float clarity_absorption = 1.28;
uniform float refract_strength = 0.018;
uniform float refl_distort_x = 0.013;
uniform float refl_distort_y = 0.038;
uniform float reflection_strength = 0.76;
uniform float reflection_gain = 0.78;
uniform float lantern_glow_boost = 0.95;
uniform float sun_sparkle_strength = 0.78;
uniform float caustic_strength = 0.30;

// Dynamic moored wooden boat pose for exact hull Contact AO & wake ripples
uniform vec2 boat_center_xz = vec2(3.45, 4.15);
uniform float boat_yaw = -0.41888; // -24 deg

varying vec3 v_world_pos;

// Smooth C1 quintic 2D gradient noise (zero pixel-block mosaic)
vec2 hash22(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	vec2 h = fract((p3.xx + p3.yz) * p3.zy);
	float ang = h.x * 6.2831853;
	return vec2(cos(ang), sin(ang));
}

float grad_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

	float a = dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0));
	float b = dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));

	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Stream mask flowing from waterfall (-5.1, -6.3) under stone arch bridge (-3.2, 1.6) into pond
float compute_stream_mask(vec2 xz) {
	float stream_cx = mix(-5.05, -3.15, smoothstep(-6.8, 1.6, xz.y))
		+ smoothstep(1.6, 5.2, xz.y) * 0.65;
	float dist = abs(xz.x - stream_cx);
	float width = mix(1.40, 2.25, smoothstep(-6.0, 3.2, xz.y));
	float lat = smoothstep(width, 0.25, dist);
	float lon = smoothstep(-8.4, -5.8, xz.y) * smoothstep(5.6, 1.0, xz.y);
	return lat * lon;
}

// Dual-layer scrolling anisotropic horizontal fine wavelets + silky close-up micro-ripples
float wave_height(vec2 xz, float t, float stream_m) {
	// Elongated horizontally along X, finely packed along Z for tranquil jade-lake ripples
	vec2 p1 = xz * vec2(1.15, 3.85) + vec2(t * 0.20, -t * 0.42);
	vec2 p2 = xz * vec2(2.05, 6.75) + vec2(-t * 0.24, -t * 0.54);
	vec2 p3 = xz * vec2(4.20, 12.80) + vec2(t * 0.30, -t * 0.72);

	float w1 = grad_noise(p1) * 0.56;
	float w2 = grad_noise(p2) * 0.31;
	float w3 = grad_noise(p3) * 0.13;

	// Lively downstream current ripples along the waterfall -> bridge stream
	float ws = grad_noise(xz * vec2(2.4, 5.8) + vec2(0.14 * t, -t * 2.05)) * 0.40;
	return mix(w1 + w2 + w3, w1 * 0.55 + w2 * 0.35 + ws, stream_m * 0.62);
}

// Soft shallow-water caustic interference pattern projected onto underwater bed
float caustic_pattern(vec2 p, float t) {
	vec2 uv1 = p * vec2(1.45, 1.75) + vec2(t * 0.24, -t * 0.18);
	vec2 uv2 = p * vec2(1.95, 1.55) + vec2(-t * 0.20, t * 0.26);
	float n1 = grad_noise(uv1 + vec2(grad_noise(uv2) * 0.62));
	float n2 = grad_noise(uv2 - vec2(grad_noise(uv1) * 0.54));
	float ridge = 1.0 - abs(n1 + n2);
	return pow(clamp(ridge, 0.0, 1.0), 4.5);
}

// Signed distance to axis-aligned 2D box (negative inside)
float sd_box2d(vec2 p, vec2 b) {
	vec2 q = abs(p) - b;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
}

// Analytical Contact AO & hull wake ring for boat, stone bridge, waterside deck & wooden pier
void evaluate_structure_contact(vec2 xz, out float out_ao, out float out_boat_ring) {
	// 1. Moored Wooden Boat hull ellipse (world center + yaw)
	vec2 bd = xz - boat_center_xz;
	float ca = cos(boat_yaw);
	float sa = sin(boat_yaw);
	vec2 bl = vec2(bd.x * ca - bd.y * sa, bd.x * sa + bd.y * ca);
	float taper = mix(1.0, 0.50, clamp(abs(bl.y) / 1.27, 0.0, 1.0));
	vec2 ell = vec2(bl.x / (0.49 * taper), bl.y / 1.27);
	float boat_r = length(ell);
	// Deep rich Contact AO hugging the boat hull so the skiff sits heavily in the lake
	float boat_ao = (1.0 - smoothstep(0.72, 1.55, boat_r)) * 0.86;
	out_boat_ring = smoothstep(0.92, 1.08, boat_r) * (1.0 - smoothstep(1.10, 1.58, boat_r));

	// 2. Stone Arch Bridge shadow tunnel (world X in [-5.85, -0.55], Z in [0.63, 2.57])
	float d_bridge = sd_box2d(xz - vec2(-3.20, 1.60), vec2(2.58, 0.98));
	float arch_pier_bias = 0.56 + 0.44 * smoothstep(0.55, 2.25, abs(xz.x - (-3.20)));
	float bridge_ao = (1.0 - smoothstep(-0.12, 0.90, d_bridge)) * 0.68 * arch_pier_bias;

	// 3. Waterside Wooden Deck front overhang (X in [1.15, 7.65], Z in [1.75, 2.52])
	float d_deck = sd_box2d(xz - vec2(4.40, 2.15), vec2(3.25, 0.44));
	float deck_ao = (1.0 - smoothstep(-0.10, 0.72, d_deck)) * 0.72;

	// 4. Wooden Pier overhang (X in [4.65, 6.20], Z in [2.42, 5.34])
	float d_pier = sd_box2d(xz - vec2(5.42, 3.88), vec2(0.80, 1.48));
	float pier_ao = (1.0 - smoothstep(-0.10, 0.62, d_pier)) * 0.70;

	out_ao = clamp(max(max(boat_ao, bridge_ao), max(deck_ao, pier_ao)), 0.0, 0.90);
}

// Reconstruct exact Godot 4.7 Forward+ Reverse-Z view-space position from depth buffer
vec3 reconstruct_view_pos(vec2 uv, float raw_d, mat4 inv_proj) {
	vec4 ndc = vec4(uv * 2.0 - 1.0, max(raw_d, 1e-6), 1.0);
	vec4 vp = inv_proj * ndc;
	return vp.xyz / vp.w;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	float sm = compute_stream_mask(wp.xz);
	float h = wave_height(wp.xz, TIME * wave_speed, sm);
	wp.y += h * 0.010;
	v_world_pos = wp.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec2 xz = v_world_pos.xz;
	float stream_m = compute_stream_mask(xz);

	// 1. Fine anisotropic ripple normal (smooth C1 central difference)
	float eps = 0.048;
	float h_c = wave_height(xz, t, stream_m);
	float h_x = wave_height(xz + vec2(eps, 0.0), t, stream_m);
	float h_z = wave_height(xz + vec2(0.0, eps), t, stream_m);
	float dhdx = (h_x - h_c) / eps;
	float dhdz = (h_z - h_c) / eps;
	vec3 n_world = normalize(vec3(-dhdx * normal_strength, 1.0, -dhdz * normal_strength));

	// Crisp micro-facet normal for pinpoint sunlit diamond glints
	float mf_x = grad_noise(xz * vec2(6.8, 19.5) + vec2(t * 0.45, -t * 1.05));
	float mf_z = grad_noise(xz * vec2(6.8, 19.5) + vec2(11.3 - t * 0.35, -t * 1.25));
	vec3 n_sparkle = normalize(n_world + vec3(mf_x * 0.22, 0.0, mf_z * 0.34));

	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);

	// 2. Godot 4.7 Reverse-Z Real Water Depth (unperturbed baseline)
	float raw_d0 = texture(depth_tex, SCREEN_UV).r;
	vec3 bg_view_0 = reconstruct_view_pos(SCREEN_UV, raw_d0, INV_PROJECTION_MATRIX);
	vec3 bg_world_0 = (INV_VIEW_MATRIX * vec4(bg_view_0, 1.0)).xyz;
	float vert_depth_0 = max(0.0, v_world_pos.y - bg_world_0.y);

	// 3. Depth-Gated Underwater Refraction (strictly eliminates above-water ghosting)
	float refr_taper = smoothstep(0.015, 0.40, vert_depth_0);
	vec2 refr_offset = vec2(n_world.x * 0.72, n_world.z * 1.15) * refract_strength * refr_taper;
	vec2 refr_uv = clamp(SCREEN_UV + refr_offset, vec2(0.002), vec2(0.998));

	float raw_d_r = texture(depth_tex, refr_uv).r;
	vec3 bg_view_r = reconstruct_view_pos(refr_uv, raw_d_r, INV_PROJECTION_MATRIX);
	vec3 bg_world_r = (INV_VIEW_MATRIX * vec4(bg_view_r, 1.0)).xyz;

	bool refr_is_underwater = (bg_view_r.z < VERTEX.z - 0.012) && (bg_world_r.y < v_world_pos.y + 0.022);
	vec2 final_refr_uv = refr_is_underwater ? refr_uv : SCREEN_UV;
	vec3 final_bg_view = refr_is_underwater ? bg_view_r : bg_view_0;
	vec3 final_bg_world = refr_is_underwater ? bg_world_r : bg_world_0;

	float ray_depth = clamp(VERTEX.z - final_bg_view.z, 0.0, 14.0);
	float vert_depth = clamp(v_world_pos.y - final_bg_world.y, 0.0, 6.0);

	// 4. Structure Contact AO + Wet Shoreline Crevice AO
	float struct_ao = 0.0;
	float boat_ring_mask = 0.0;
	evaluate_structure_contact(xz, struct_ao, boat_ring_mask);
	float shore_crevice_ao = (1.0 - smoothstep(0.0, 0.22, vert_depth_0)) * 0.52;
	float contact_ao = clamp(max(struct_ao, shore_crevice_ao), 0.0, 0.90);

	// 5. Beer-Lambert Rich Emerald-Jade -> Deep Ink-Teal Absorption + Shallow Soft Caustics
	vec3 underwater_raw = texture(screen_tex, final_refr_uv).rgb;

	float caustic = caustic_pattern(final_bg_world.xz, t);
	float caustic_mask = smoothstep(0.03, 0.18, vert_depth) * smoothstep(1.30, 0.24, vert_depth);
	vec3 caustic_tint = mix(vec3(0.45, 0.88, 0.68), vec3(0.18, 0.38, 0.52), dusk_amount);
	vec3 underwater_lit = underwater_raw + caustic_tint * caustic * caustic_mask * caustic_strength * (1.0 - contact_ao * 0.82);

	// Rich emerald-jade Beer-Lambert absorption (red absorbs fastest, blue moderate, green clearest)
	vec3 absorb_coeff = vec3(2.10, 0.70, 1.02) * clarity_absorption;
	vec3 transmittance = exp(-absorb_coeff * ray_depth);

	float depth_grad = 1.0 - exp(-vert_depth * 1.65);
	vec3 stream_jade = mix(shallow_color * 1.24, shallow_color * 0.86, dusk_amount);
	vec3 volume_col = mix(mix(shallow_color, stream_jade, stream_m * 0.50), deep_color, depth_grad);
	vec3 refracted_col = mix(volume_col, underwater_lit, transmittance);

	// Deep grounded Contact AO beneath boat, bridge, wooden deck, pier & shoreline boulders
	refracted_col *= (1.0 - contact_ao * 0.64);

	// 6. Real-Time Planar Mirror Reflection with Crisp Anisotropic Liquid-Gold Shimmer
	vec2 base_refl_uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y);
	float refl_edge_damp = mix(0.25, 1.0, smoothstep(0.0, 0.22, vert_depth_0));
	// Gentle distance scaling so close-ups stay smooth and silky rather than over-distorted
	float cam_dist = length(INV_VIEW_MATRIX[3].xyz - v_world_pos);
	float dist_scale = clamp(cam_dist / 16.0, 0.58, 1.12);
	vec2 r_off = vec2(n_world.x * refl_distort_x, n_world.z * refl_distort_y) * refl_edge_damp * dist_scale;
	vec2 r_uv_raw = base_refl_uv + r_off;
	vec2 r_uv_c = clamp(r_uv_raw, vec2(0.002), vec2(0.998));

	// Micro 3-tap vertical anisotropic sample for silky reflections & unbroken lantern shimmer columns
	float sweep_y = (0.0032 + abs(n_world.z) * 0.0072) * refl_edge_damp * dist_scale;
	vec2 r_uv_u = clamp(r_uv_c + vec2(0.0, sweep_y), vec2(0.002), vec2(0.998));
	vec2 r_uv_d = clamp(r_uv_c - vec2(0.0, sweep_y), vec2(0.002), vec2(0.998));

	vec3 refl_c = texture(reflection_tex, r_uv_c).rgb;
	vec3 refl_u = texture(reflection_tex, r_uv_u).rgb;
	vec3 refl_d = texture(reflection_tex, r_uv_d).rgb;
	vec3 refl_sample = refl_c * 0.54 + (refl_u + refl_d) * 0.23;

	float oob_x = max(0.0, max(-r_uv_raw.x, r_uv_raw.x - 1.0));
	float oob_y = max(0.0, max(-r_uv_raw.y, r_uv_raw.y - 1.0));
	float vp_valid = 1.0 - smoothstep(0.0, 0.08, max(oob_x, oob_y));
	// Subtle emerald water tint + rich daytime contrast curve (matches deep velvety reference pond)
	vec3 refl_graded = mix(pow(max(refl_sample, vec3(0.0)), vec3(1.22)), refl_sample, dusk_amount);
	vec3 jade_refl_tint = mix(vec3(0.66, 0.94, 0.84), vec3(0.86, 0.92, 1.00), dusk_amount);
	vec3 refl_col = mix(sky_fallback_color, refl_graded * jade_refl_tint * reflection_gain, vp_valid * reflection_enabled);

	// Strict emissive lantern & glowing warm window detector (triggers on lanterns/warm windows, never sunlit plaster)
	vec3 peak_refl = max(refl_c, max(refl_u, refl_d));
	float warm_sat = (peak_refl.r - peak_refl.b) / max(peak_refl.r, 0.001);
	float warm_excess = peak_refl.r - peak_refl.b * 1.56;
	float warm_gate = smoothstep(0.56, 0.90, peak_refl.r)
		* smoothstep(0.30, 0.65, warm_sat)
		* smoothstep(0.12, 0.38, warm_excess);
	// Break warm emissive reflection into tight, jewel-like horizontal golden light filaments
	float wave_crest = smoothstep(-0.08, 0.44, n_world.z * 3.1 + h_c * 0.72);
	float tight_bars = pow(wave_crest, 1.75);
	vec3 gold_tone = mix(vec3(1.0, 0.60, 0.18), vec3(1.0, 0.56, 0.18), dusk_amount);
	vec3 lantern_filaments = gold_tone * peak_refl.r * warm_gate * (0.16 + 1.08 * tight_bars) * lantern_glow_boost * vp_valid * reflection_enabled;

	// Art-directed Fresnel: transparent jade in shallow shoreline, clear rich reflections across mid/deep pond
	vec3 cam_world = INV_VIEW_MATRIX[3].xyz;
	vec3 view_dir_world = normalize(cam_world - v_world_pos);
	float ndotv = clamp(dot(n_world, view_dir_world), 0.0, 1.0);
	float fresnel_curve = mix(0.20, 0.76, pow(1.0 - ndotv, 2.5));
	float shallow_refl_taper = mix(0.24, 1.0, smoothstep(0.02, 0.44, vert_depth_0));
	float refl_weight = clamp(fresnel_curve * reflection_strength * shallow_refl_taper, 0.0, 0.82);
	vec3 refl_grounded = refl_col * (1.0 - contact_ao * 0.44);

	vec3 water_optical = mix(refracted_col, refl_grounded, refl_weight);
	water_optical += lantern_filaments * (0.34 + 0.58 * refl_weight);

	// 7. Delicate Depth-Driven Contact Ripples, Whisper Micro-Foam & Waterfall Downstream Foam
	float foam_n1 = grad_noise(xz * vec2(3.8, 4.8) + vec2(t * 0.24, -t * 0.90)) * 0.5 + 0.5;
	float foam_n2 = grad_noise(xz * vec2(8.2, 10.2) + vec2(-t * 0.34, -t * 1.45)) * 0.5 + 0.5;
	float foam_tex = foam_n1 * 0.58 + foam_n2 * 0.42;

	// Delicate broken concentric contact ripples around rocks, shore ledges, pilings & bridge bases
	float contact_band = (1.0 - smoothstep(0.01, 0.20, vert_depth_0)) * smoothstep(0.0, 0.018, vert_depth_0);
	float ripple_rings = sin(vert_depth_0 * 52.0 - t * 2.4 + foam_n1 * 4.2) * 0.5 + 0.5;
	float contact_ripple = contact_band * smoothstep(0.64, 0.94, ripple_rings) * smoothstep(0.32, 0.74, foam_n2) * 0.20;

	// Ultra-thin lacy micro-foam right at the water-solid intersection (never a thick chalky band)
	float shore_foam = (1.0 - smoothstep(0.0, 0.052, vert_depth_0)) * smoothstep(0.42, 0.80, foam_tex) * 0.32;

	// Whisper-fine concentric wake ripple around moored wooden boat hull
	float boat_wave = sin(length(xz - boat_center_xz) * 18.0 - t * 2.6 + foam_n1 * 2.6) * 0.5 + 0.5;
	float boat_ripple = boat_ring_mask * smoothstep(0.66, 0.95, boat_wave) * 0.22;

	// Waterfall plunge splash & lacy downstream foam under stone arch bridge
	float plunge_zone = smoothstep(3.1, 0.3, length(xz - vec2(-5.1, -6.2)));
	float stream_foam_n = grad_noise(xz * vec2(2.8, 5.6) + vec2(0.0, -t * 2.5)) * 0.5 + 0.5;
	float stream_foam_n2 = grad_noise(xz * vec2(6.0, 11.5) + vec2(0.35 * t, -t * 3.4)) * 0.5 + 0.5;
	float stream_lacy = smoothstep(0.50, 0.82, stream_foam_n * 0.56 + stream_foam_n2 * 0.44);
	float waterfall_foam = plunge_zone * (0.44 + 0.38 * stream_foam_n2)
		+ stream_m * stream_lacy * mix(0.38, 0.12, smoothstep(-5.0, 3.6, xz.y));

	float total_foam = clamp(shore_foam + contact_ripple + boat_ripple + waterfall_foam, 0.0, 0.82);
	float foam_ao = 1.0 - struct_ao * 0.42;

	// 8. Restrained Daytime Pinpoint Sunlight Sparkles (aligned with upper-left Tyndall sunbeams)
	vec3 half_sun = normalize(normalize(sun_dir_world) + view_dir_world);
	vec3 beam_dir = normalize(vec3(-0.34, 0.54, -0.77));
	vec3 half_beam = normalize(beam_dir + view_dir_world);
	float s1 = pow(max(dot(n_sparkle, half_sun), 0.0), 180.0);
	float s2 = pow(max(dot(n_sparkle, half_beam), 0.0), 340.0);
	float glint_cell = grad_noise(xz * vec2(4.8, 12.5) + vec2(t * 0.55, -t * 0.95)) * 0.5 + 0.5;
	float glint_cell2 = grad_noise(xz * vec2(9.2, 22.0) + vec2(-t * 0.45, -t * 1.35)) * 0.5 + 0.5;
	float sparkle_break = smoothstep(0.58, 0.88, glint_cell) * smoothstep(0.52, 0.86, glint_cell2);
	float sparkle_val = s1 * 0.90 + s2 * 3.8 * sparkle_break;
	float sparkle_mask = (1.0 - dusk_amount) * (1.0 - contact_ao * 0.90) * (1.0 - total_foam * 0.85);
	vec3 sun_sparkle = sun_color * sparkle_val * sun_sparkle_strength * sparkle_mask;

	// Composite: real-time PBR foam & shadow-receiving base + pre-lit refraction/reflection/sparkles
	vec3 foam_lit_albedo = foam_color * foam_ao;
	ALBEDO = mix(volume_col * 0.14, foam_lit_albedo, total_foam);
	EMISSION = water_optical * (1.0 - total_foam * 0.78) + sun_sparkle + foam_color * total_foam * mix(0.10, 0.05, dusk_amount) * foam_ao;
	ROUGHNESS = mix(0.075, 0.44, total_foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.62, 0.14, total_foam);
	ALPHA = 1.0;
}
