shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/roof_map.gdshaderinc"

// Strict Nearest sampling + repeat for crisp pixel-art PBR (UV and Triplanar)
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_nearest, repeat_enable;
uniform sampler2D metallic_tex : hint_default_white, filter_nearest, repeat_enable;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float has_albedo_tex = 1.0;
uniform float has_normal_tex = 0.0;
uniform float normal_scale = 0.85;
uniform float has_roughness_tex = 0.0;
uniform vec4 roughness_channel_mask = vec4(0.0, 1.0, 0.0, 0.0);
uniform float roughness_val = 0.85;
uniform float has_metallic_tex = 0.0;
uniform vec4 metallic_channel_mask = vec4(0.0, 0.0, 1.0, 0.0);
uniform float metallic_val = 0.0;

// Triplanar terrain support (matches TextureLoader.make_pixel_pbr)
uniform float use_triplanar = 0.0;
uniform vec3 uv1_scale = vec3(1.0, 1.0, 1.0);

// Surface role:
// 0 = generic, 1 = grass/cliff_moss, 2 = roof_tile, 3 = stone/cobble/bridge,
// 4 = wood/dock/boat/props, 5 = plaster, 6 = metal, 7 = cliff/shore_rock, 8 = underwater_bank
uniform int surface_role = 0;

// Unified season & weather parameters
uniform vec4 season_weights = vec4(0.0, 1.0, 0.0, 0.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float snow_swept : hint_range(0.0, 1.0) = 0.0; // 0 雪盖满，越大露出来的石板越多
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

// Teahouse interior dry & snow-free spatial shelter box:
// x in [1.85, 6.55], z in [-3.35, 0.25], y < 3.4
uniform vec3 shelter_min = vec3(1.85, -10.0, -3.35);
uniform vec3 shelter_max = vec3(6.55, 3.40, 0.25);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec4 sample_triplanar(sampler2D tex, vec3 wp, vec3 wn) {
	vec3 w = pow(abs(wn), vec3(6.0));
	w /= max(dot(w, vec3(1.0)), 1e-5);
	vec3 p = wp * uv1_scale;
	vec4 tx = texture(tex, vec2(p.z, -p.y));
	vec4 ty = texture(tex, vec2(p.x, p.z));
	vec4 tz = texture(tex, vec2(p.x, -p.y));
	return tx * w.x + ty * w.y + tz * w.z;
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 uv_s = UV * uv1_scale.xy;
	vec4 tex = vec4(1.0);
	if (has_albedo_tex > 0.5) {
		tex = (use_triplanar > 0.5)
			? sample_triplanar(albedo_tex, v_world_pos, v_world_normal)
			: texture(albedo_tex, uv_s);
	}

	float rgh = roughness_val;
	if (has_roughness_tex > 0.5) {
		vec4 rt = (use_triplanar > 0.5)
			? sample_triplanar(roughness_tex, v_world_pos, v_world_normal)
			: texture(roughness_tex, uv_s);
		rgh = clamp(dot(rt, roughness_channel_mask) * roughness_val, 0.05, 1.0);
	}

	float met = metallic_val;
	if (has_metallic_tex > 0.5) {
		vec4 mt = (use_triplanar > 0.5)
			? sample_triplanar(metallic_tex, v_world_pos, v_world_normal)
			: texture(metallic_tex, uv_s);
		met = clamp(dot(mt, metallic_channel_mask) * metallic_val, 0.0, 1.0);
	}

	vec3 n_map = vec3(0.5, 0.5, 1.0);
	if (has_normal_tex > 0.5) {
		n_map = (use_triplanar > 0.5)
			? sample_triplanar(normal_tex, v_world_pos, v_world_normal).rgb
			: texture(normal_tex, uv_s).rgb;
	}

	vec3 base_col = tex.rgb * albedo_color.rgb;
	float luma = dot(base_col, vec3(0.299, 0.587, 0.114));

	float w_spring = season_weights.x;
	float w_summer = season_weights.y;
	float w_autumn = season_weights.z;
	float w_winter = season_weights.w;

	// Pixel-quantized world noise for crisp HD-2D seasonal breakup & snow edge
	float pix_coarse = hash13(floor(v_world_pos * 4.5));
	float pix_fine = hash13(floor(v_world_pos * 11.0));
	float pix_noise = pix_coarse * 0.55 + pix_fine * 0.45;

	vec3 col_spring = base_col;
	vec3 col_summer = base_col;
	vec3 col_autumn = base_col;
	vec3 col_winter = base_col;

	if (surface_role == 1) {
		// Grass banks & cliff moss: rich Jiangnan amber-ochre dry grass in autumn (never pale sand!)
		col_spring = base_col * vec3(1.06, 1.15, 0.80);
		vec3 aut_grass = mix(vec3(0.26, 0.19, 0.08), vec3(0.56, 0.40, 0.16), clamp(luma * 2.05 + (pix_coarse - 0.5) * 0.24, 0.0, 1.0));
		col_autumn = mix(base_col * vec3(0.96, 0.74, 0.38), aut_grass, 0.74);
		col_winter = mix(base_col * vec3(0.72, 0.78, 0.76), vec3(luma) * vec3(0.74, 0.80, 0.84), 0.55);
	} else if (surface_role == 2) {
		// Blue-gray teahouse roof tiles
		col_spring = base_col * vec3(1.00, 1.04, 1.05);
		col_autumn = base_col * vec3(1.03, 0.98, 0.92);
		col_winter = base_col * vec3(0.88, 0.94, 1.04);
	} else if (surface_role == 3 || surface_role == 7) {
		// Stone arch bridge, cobble paths, plinths, cliffs & shoreline boulders
		col_spring = base_col * vec3(1.00, 1.03, 1.00);
		col_autumn = base_col * vec3(1.05, 0.98, 0.90);
		col_winter = base_col * vec3(0.90, 0.95, 1.04);
	} else if (surface_role == 4) {
		// Wooden deck, pier, redwood columns/rails, boat, fences & crates
		col_spring = base_col * vec3(1.02, 1.02, 0.98);
		col_autumn = base_col * vec3(1.06, 0.98, 0.90);
		col_winter = base_col * vec3(0.94, 0.96, 1.00);
	} else if (surface_role == 5) {
		// White plaster walls
		col_spring = base_col * vec3(1.01, 1.02, 1.00);
		col_autumn = base_col * vec3(1.03, 0.99, 0.93);
		col_winter = base_col * vec3(0.95, 0.97, 1.02);
	}

	vec3 col = col_spring * w_spring + col_summer * w_summer + col_autumn * w_autumn + col_winter * w_winter;

	// Strict Teahouse Interior Shelter Mask: x in [1.85, 6.55], z in [-3.35, 0.25], y < 3.4
	// Guarantees interior tea room & covered veranda floor stay 100% dry and snow-free!
	float in_x = step(shelter_min.x, v_world_pos.x) * step(v_world_pos.x, shelter_max.x);
	float in_z = step(shelter_min.z, v_world_pos.z) * step(v_world_pos.z, shelter_max.z);
	float in_y = step(v_world_pos.y, shelter_max.y);
	float shelter_mask = max(in_x * in_z * in_y, under_roof(v_world_pos)); // 头上有瓦、有棚就不落雪

	// Waterline guard: never accumulate snow underwater or in damp waterline trim
	float above_water = smoothstep(snow_floor, snow_floor + 0.10, v_world_pos.y);

	// Winter pixel snow accumulation (world_normal.y > 0.52 + crisp pixel-quantized edge)
	float snow_mask = 0.0;
	if (snow_amount > 0.005 && surface_role != 8) {
		float ny = v_world_normal.y;
		// Role-tuned snow affinity: roof tiles, grass & cliffs gather thicker blankets;
		// wooden pier edges & cobble stone keep tasteful patchy footpath readability
		float role_bias = 0.0;
		float role_cap = 1.0;
		if (surface_role == 1) {
			role_bias = 0.14;
			role_cap = 0.96;
		} else if (surface_role == 2) {
			// Curved teahouse blue-gray gable roof tiles: rich crisp white snow blanket with subtle tile ridges
			role_bias = 0.26;
			float tile_grooves = clamp((n_map.r - 0.5) * 0.26 + (luma - 0.34) * 0.22, -0.10, 0.12);
			role_bias += tile_grooves;
			role_cap = 0.96;
		} else if (surface_role == 3) {
			// Stone bridge walkway, stone parapets, cobble paths, exposed front steps
			role_bias = 0.09;
			role_cap = 0.88;
		} else if (surface_role == 4) {
			// Wooden dock/pier/rails/boat: snowy edges & rail tops while keeping wood grain readable
			float edge_pix = hash13(floor(v_world_pos * 3.5));
			role_bias = -0.02 + edge_pix * 0.18;
			role_cap = 0.78;
		} else if (surface_role == 7) {
			// Cliff ledges & shoreline boulders
			role_bias = 0.10;
			role_cap = 0.92;
		} else if (surface_role == 5 || surface_role == 6) {
			role_bias = -0.08;
			role_cap = 0.65;
		}

		// Core threshold: world_normal.y > 0.52 modulated by crisp pixel noise edge
		float snow_score = ny + role_bias + (pix_noise - 0.5) * 0.22;
		float thresh = mix(0.92, 0.52, snow_amount);
		float hard_edge = smoothstep(thresh - 0.032, thresh + 0.032, snow_score);
		// Strictly require upward-facing surfaces (curved gable roof tiles allow down to ~36 deg slope)
		float min_ny = (surface_role == 2) ? 0.34 : 0.44;
		hard_edge *= smoothstep(min_ny, min_ny + 0.12, ny + role_bias * 0.18);

		snow_mask = hard_edge * role_cap * above_water * (1.0 - shelter_mask);
		if (snow_swept > 0.0) { // 有人走、有人扫的街面，雪一片一片的
			snow_mask *= step(snow_swept, patch_noise(v_world_pos.xz));
		}
		vec3 snow_col = mix(vec3(0.88, 0.93, 0.99), vec3(0.98, 0.99, 1.00), pix_fine);
		col = mix(col, snow_col, snow_mask);
	}

	// Rain wetness darkening & glossy specular reflection (shielded inside teahouse!)
	float wet_role_scale = (surface_role == 8) ? 0.2 : 1.0;
	float up_wet = mix(0.45, 1.0, smoothstep(0.15, 0.70, max(v_world_normal.y, 0.0)));
	float local_wet = wetness * wet_role_scale * up_wet * (1.0 - shelter_mask) * (1.0 - snow_mask * 0.85);
	// Micro rain-puddle sheen variation on horizontal stone/roof/wood surfaces
	float puddle = smoothstep(0.42, 0.82, pix_coarse) * smoothstep(0.68, 0.92, v_world_normal.y) * local_wet;

	col *= mix(1.0, 0.70, local_wet);
	rgh = mix(rgh, mix(0.28, 0.11, puddle), local_wet);
	rgh = mix(rgh, 0.78, snow_mask);

	if (has_normal_tex > 0.5) {
		NORMAL_MAP = mix(n_map, vec3(0.5, 0.5, 1.0), clamp(snow_mask * 0.70 + puddle * 0.55, 0.0, 0.85));
		NORMAL_MAP_DEPTH = normal_scale;
	}

	ALBEDO = col;
	// Subtle moonlit snow ambient lift keeps snow-capped gable roof & bridge crisp even in winter dusk & lake reflection!
	EMISSION = vec3(0.76, 0.86, 0.98) * snow_mask * ((surface_role == 2) ? 0.095 : 0.055);
	ROUGHNESS = rgh;
	METALLIC = met * (1.0 - snow_mask);
	SPECULAR = mix(0.42, 0.86, clamp(local_wet + puddle * 0.4, 0.0, 1.0));
}
