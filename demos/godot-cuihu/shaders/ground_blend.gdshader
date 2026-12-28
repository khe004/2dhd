shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

#include "res://shaders/roof_map.gdshaderinc"

// 草、土、石混合地面（任务 #40）：草地打底，土路按折线铺在里面，边缘是不规则的像素锯齿，草地里散着小土斑。
// 参数由 scripts/ground_blend.gd 填；四季、雪、雨的参数名和 world_season_pbr 一致，AtmosphereSystem 直接能同步。

const int MAX_POINTS = 48;
const float PX = 0.0175; // 一个美术像素

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable; // 草
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D dirt_normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float use_triplanar = 1.0; // 只给像素密度门禁读
uniform vec3 uv1_scale = vec3(0.893);
uniform float dirt_uv_scale = 0.4464;

// 折线点：xy = 世界 XZ，z = 半宽（米），w = 1 表示从上一个点连过来，0 表示另起一条
uniform vec4 path_points[MAX_POINTS];
uniform int path_count = 0;
uniform float edge_rough = 0.85;      // 路边进出的幅度（米）
uniform float patch_amount : hint_range(0.0, 1.0) = 0.5; // 草地里小土斑的多少
uniform float seed = 0.0;

// 石头层：岩台侧面用石头，地面上可以零星露出石板。默认都关着，只有草和土
uniform sampler2D rock_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D rock_normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float rock_uv_scale = 0.4464;
uniform float rock_sides = 0.0;       // 1 = 陡面是石头，草从上沿垂下来（网格的 UV2.y = 离上沿多少米）
uniform float rock_amount : hint_range(0.0, 1.0) = 0.0; // 平地上露出石头的多少
const int MAX_ROCK_SPOTS = 24;
uniform vec4 rock_spots[MAX_ROCK_SPOTS]; // xy = 世界 XZ，z = 半径：石头、岩台脚下露出的石地
uniform int rock_spot_count = 0;

// 湖岸：这个高度以下是湿泥和水底的碎石，越深越暗。默认关着
uniform float water_line = -999.0;

uniform vec3 grass_tint = vec3(1.0);
uniform vec3 dirt_tint : source_color = vec3(1.0);

uniform vec4 season_weights = vec4(0.0, 1.0, 0.0, 0.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float snow_cover : hint_range(0.0, 1.0) = 0.42; // 满雪时草地被盖住的比例；棋盘不能全白，不然看不清格子
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
uniform vec3 shelter_min = vec3(999.0);
uniform vec3 shelter_max = vec3(999.0);

varying vec3 v_wp;
varying vec3 v_wn;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0)), f.x), f.y);
}

// 到土路边的距离，路里为负
float path_distance(vec2 p) {
	float d = 1e4;
	for (int i = 0; i < path_count; i++) {
		vec4 b = path_points[i];
		if (b.w > 0.5) {
			vec4 a = path_points[i - 1];
			vec2 ab = b.xy - a.xy;
			float t = clamp(dot(p - a.xy, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
			d = min(d, distance(p, a.xy + ab * t) - mix(a.z, b.z, t));
		}
	}
	return d;
}

float ground_field(vec2 p) {
	vec2 s = p + vec2(seed * 17.3, seed * 9.1);
	float d = path_distance(p) + ((vnoise(s * 0.85) - 0.5) * 1.5 + (vnoise(s * 2.6) - 0.5) * 0.7) * edge_rough;
	float spot = (vnoise(s * 0.62 + 41.0) * 0.72 + vnoise(s * 1.9 + 7.0) * 0.28);
	return min(d, (mix(1.0, 0.70, patch_amount) - spot) * 3.0);
}

// 平地上露石头的地方，露出为负
float rock_field(vec2 p) {
	vec2 s = p + vec2(seed * 5.7, seed * 13.9);
	float f = (mix(1.0, 0.62, rock_amount) - (vnoise(s * 0.7 + 90.0) * 0.7 + vnoise(s * 2.3 + 60.0) * 0.3)) * 3.0;
	float wob = (vnoise(s * 2.1 + 15.0) - 0.5) * 0.9;
	for (int i = 0; i < rock_spot_count; i++) {
		f = min(f, distance(p, rock_spots[i].xy) - rock_spots[i].z + wob);
	}
	return f;
}

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	bool top = v_wn.y > 0.5;
	vec2 uv = top ? v_wp.xz : (abs(v_wn.x) > 0.5 ? vec2(v_wp.z, -v_wp.y) : vec2(v_wp.x, -v_wp.y));

	// 边缘按 3 像素一格取整，再撒 1 像素的碎点，做出手画的锯齿
	float f = ground_field((floor(v_wp.xz / (PX * 3.0)) + 0.5) * PX * 3.0);
	float speck = hash12(floor(v_wp.xz / PX) + seed);
	float dirt = top ? step(f + (speck - 0.5) * 0.16, 0.0) : 1.0;

	float rock = 0.0;
	if (top && (rock_amount > 0.0 || rock_spot_count > 0)) {
		rock = step(rock_field((floor(v_wp.xz / (PX * 3.0)) + 0.5) * PX * 3.0) + (speck - 0.5) * 0.14, 0.0);
	} else if (!top && rock_sides > 0.5) {
		// 草沿上边垂下来，长短不一
		float col_n = hash12(vec2(floor((uv.x) / (PX * 2.0)), 7.0 + seed));
		float hang = 0.03 + 0.17 * col_n * col_n + 0.16 * vnoise(vec2(uv.x * 1.7, seed));
		rock = step(hang, UV2.y);
		dirt = 0.0;
	}

	vec3 g = texture(albedo_tex, uv * uv1_scale.x).rgb;
	vec3 d = texture(dirt_tex, uv * dirt_uv_scale).rgb * dirt_tint;
	float luma = dot(g, vec3(0.299, 0.587, 0.114));
	// 草地加一点细碎明暗和大块深浅，免得一整片平
	float fine = floor(hash12(floor(v_wp.xz / (PX * 2.0)) + 3.0) * 4.0) / 3.0;
	float broad = floor(vnoise(v_wp.xz * 0.38 + seed) * 5.0) / 4.0;
	g *= grass_tint * mix(0.78, 1.18, fine) * mix(0.84, 1.12, broad);
	luma *= mix(0.78, 1.18, fine) * mix(0.84, 1.12, broad);

	vec3 g_autumn = mix(vec3(0.050, 0.056, 0.016), vec3(0.27, 0.262, 0.105), clamp(luma * 3.4, 0.0, 1.0));
	vec3 g_winter = mix(g, vec3(luma) * vec3(1.02, 0.97, 0.86), 0.85);
	vec3 grass = g * vec3(1.06, 1.12, 0.82) * season_weights.x + g * season_weights.y + g_autumn * season_weights.z + g_winter * season_weights.w;
	d *= mix(0.92, 1.06, broad);
	d = mix(d, d * vec3(0.86, 0.90, 0.98), season_weights.w);
	// 草比土高一点：土路靠边那一线压暗，像草的影子
	d *= mix(0.68, 1.0, smoothstep(0.02, 0.14, -f));
	if (!top) {
		d *= 0.62;
	}
	float snow_here = 1.0;
	vec3 col = mix(grass, d, dirt);
	if (rock > 0.5) {
		col = texture(rock_tex, uv * rock_uv_scale).rgb * mix(0.88, 1.08, broad);
		// 石头上零星的苔点；贴水的一截发暗
		float moss = step(0.70, vnoise(uv * 1.9 + seed) * 0.8 + hash12(floor(uv / (PX * 2.0))) * 0.25);
		col = mix(col, grass * 0.9, moss * 0.75);
		col *= mix(0.55, 1.0, smoothstep(0.10, 0.34, v_wp.y));
	}

	float shore = water_line + 0.05 + 0.10 * vnoise(v_wp.xz * 1.3 + seed) + (speck - 0.5) * 0.03 - v_wp.y;
	if (shore > 0.0) {
		vec3 bed = mix(d * vec3(0.62, 0.60, 0.52), texture(rock_tex, v_wp.xz * rock_uv_scale).rgb * vec3(0.62, 0.68, 0.58), step(0.46, vnoise(v_wp.xz * 1.1 + 31.0) * 0.8 + fine * 0.2));
		col = bed * mix(1.0, 0.20, smoothstep(0.05, 1.25, shore));
		snow_here = 0.0;
	}

	vec3 lo = step(shelter_min, v_wp);
	vec3 hi = step(v_wp, shelter_max);
	float open_sky = 1.0 - lo.x * lo.y * lo.z * hi.x * hi.y * hi.z;
	open_sky *= 1.0 - under_roof(v_wp);
	vec2 sp = floor(v_wp.xz / (PX * 3.0)) * PX * 3.0;
	float drift = vnoise(sp * 1.15 + 23.0) * 0.68 + vnoise(sp * 4.3 + 5.0) * 0.26 + speck * 0.06;
	float snow = top ? step(1.0 - snow_cover * snow_amount * (1.0 - dirt * 0.75), drift * 1.0) * step(0.02, snow_amount) * open_sky * snow_here : 0.0;
	col = mix(col, vec3(0.56, 0.62, 0.70) * mix(0.94, 1.0, fine), snow * 0.86);

	float wet = wetness * open_sky * (1.0 - snow);
	col *= mix(1.0, 0.70, wet);
	ALBEDO = col;
	NORMAL_MAP = mix(texture(normal_tex, uv * uv1_scale.x).rgb, texture(dirt_normal_tex, uv * dirt_uv_scale).rgb, dirt);
	if (rock > 0.5) {
		NORMAL_MAP = texture(rock_normal_tex, uv * rock_uv_scale).rgb;
	}
	NORMAL_MAP_DEPTH = (top || rock > 0.5) ? 0.7 * (1.0 - snow) : 0.0;
	ROUGHNESS = mix(0.94, 0.42, wet * mix(0.4, 1.0, dirt));
	SPECULAR = mix(0.22, 0.55, wet);
}
