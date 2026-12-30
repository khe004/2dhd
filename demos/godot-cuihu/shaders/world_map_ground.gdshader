shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// 江湖大地图的地面（看板 #67）：草、土路、山石、水边的泥。路、水、石头各有多远由网格的顶点色带进来，
// 边缘再按美术像素撒碎。四季、雪、雨的参数名和 ground_blend 一致，AtmosphereSystem 直接能同步。

const float PX = 0.0175;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable; // 草
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D rock_normal_tex : hint_normal, filter_nearest, repeat_enable;
uniform float use_triplanar = 1.0; // 只给像素密度门禁读
uniform vec3 uv1_scale = vec3(0.893);
uniform float dirt_uv_scale = 0.4464;
uniform float rock_uv_scale = 0.4464;
uniform float road_half = 0.95; // 路的半宽（米）

uniform vec4 season_weights = vec4(0.0, 1.0, 0.0, 0.0);
uniform float snow_amount : hint_range(0.0, 1.0) = 0.0;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_wp;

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

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// 顶点色：r = 离路（/8 米），g = 离水（-2 到 6 米），b = 露石，a = 林子
	float road = COLOR.r * 8.0;
	float shore = COLOR.g * 8.0 - 2.0;
	vec2 cell = (floor(v_wp.xz / (PX * 3.0)) + 0.5) * PX * 3.0;
	float speck = hash12(floor(v_wp.xz / PX));
	float n1 = vnoise(cell * 0.85);
	float n2 = vnoise(cell * 2.6);
	float fine = floor(hash12(floor(v_wp.xz / (PX * 2.0)) + 3.0) * 4.0) / 3.0;
	float broad = floor((vnoise(v_wp.xz * 0.21) * 0.65 + vnoise(v_wp.xz * 0.77 + 9.0) * 0.35) * 6.0) / 5.0;

	vec3 g = texture(albedo_tex, v_wp.xz * uv1_scale.x).rgb;
	float shade = mix(0.80, 1.16, fine) * mix(0.72, 1.16, broad);
	g *= shade;
	float luma = dot(g, vec3(0.299, 0.587, 0.114));
	vec3 g_autumn = mix(vec3(0.050, 0.056, 0.016), vec3(0.27, 0.262, 0.105), clamp(luma * 3.4, 0.0, 1.0));
	vec3 g_winter = mix(g, vec3(luma) * vec3(1.22, 1.06, 0.76), 0.88);
	vec3 grass = g * vec3(1.06, 1.12, 0.82) * season_weights.x + g * season_weights.y + g_autumn * season_weights.z + g_winter * season_weights.w;
	grass *= mix(1.0, 0.70, COLOR.a); // 林子底下暗一些

	// 路：中间踩实了，边上参差，零星漏出几块土斑
	float edge = road - road_half + (n1 - 0.5) * 0.9 + (n2 - 0.5) * 0.45 + (speck - 0.5) * 0.12;
	float patchy = step(0.80 + 0.16 * smoothstep(1.2, 5.0, road), vnoise(cell * 0.75 + 41.0) * 0.62 + n2 * 0.28 + speck * 0.10);
	float dirt = max(step(edge, 0.0), patchy * step(0.3, shore));
	vec3 d = texture(dirt_tex, v_wp.xz * dirt_uv_scale).rgb * mix(0.90, 1.08, broad);
	d *= mix(0.72, 1.0, smoothstep(0.0, 0.16, -edge) * (1.0 - patchy) + patchy);
	d = mix(d, d * vec3(0.86, 0.90, 0.98), season_weights.w);

	// 山石：陡处按侧面贴，平处按顶面贴
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float rocky = step(0.60, COLOR.b + (n1 - 0.5) * 0.55 + (n2 - 0.5) * 0.35 + (speck - 0.5) * 0.10);
	vec2 rock_uv = wn.y > 0.72 ? v_wp.xz : (abs(wn.x) > abs(wn.z) ? vec2(v_wp.z, -v_wp.y) : vec2(v_wp.x, -v_wp.y));
	vec3 stone = texture(rock_tex, rock_uv * rock_uv_scale).rgb * vec3(0.74, 0.73, 0.62) * mix(0.74, 1.04, broad);

	vec3 col = mix(grass, d, dirt);
	col = mix(col, stone, rocky);
	float mud = step(shore + (n1 - 0.5) * 0.9 + (n2 - 0.5) * 0.4, 0.55);
	vec3 bank = d * vec3(0.66, 0.63, 0.54) * mix(1.0, 0.35, smoothstep(0.1, -1.2, shore));
	col = mix(col, bank, mud);

	vec2 sp = floor(v_wp.xz / (PX * 3.0)) * PX * 3.0;
	float drift = vnoise(sp * 1.15 + 23.0) * 0.68 + vnoise(sp * 4.3 + 5.0) * 0.26 + speck * 0.06;
	float cover = 0.72 * snow_amount * (1.0 - dirt * 0.6) * smoothstep(0.15, 0.9, wn.y);
	float snow = step(1.0 - cover, drift) * step(0.02, snow_amount) * (1.0 - mud);
	col = mix(col, vec3(0.56, 0.62, 0.70) * mix(0.94, 1.0, fine), snow * 0.86);
	float wet = wetness * (1.0 - snow);
	col *= mix(1.0, 0.70, wet);

	ALBEDO = col;
	NORMAL_MAP = rocky > 0.5 ? texture(rock_normal_tex, rock_uv * rock_uv_scale).rgb : texture(normal_tex, v_wp.xz * uv1_scale.x).rgb;
	NORMAL_MAP_DEPTH = 0.7 * (1.0 - snow);
	ROUGHNESS = mix(0.94, 0.45, wet * mix(0.4, 1.0, dirt));
	SPECULAR = mix(0.22, 0.55, wet);
}
