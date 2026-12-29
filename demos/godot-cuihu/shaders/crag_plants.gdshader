shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley;

// 山地草木卡片（任务 #72，配合 scripts/crag_flora.gd）。图集 8 列 2 行：上排往上长，下排从崖缘和石缝里往下垂。
// MultiMesh 实例：COLOR.r = 列 / 8，COLOR.g = 明暗，COLOR.b = 行（0 或 1），COLOR.a = 左右翻（不能用负缩放，法线会反，草会发黑）
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec4 season_weights = vec4(0.0, 1.0, 0.0, 0.0);
uniform float snow_amount = 0.0;
uniform float wetness = 0.0;
uniform vec2 wind_dir = vec2(0.88, 0.47);
uniform float wind_strength = 1.0;
uniform float wind_phase = 0.0;

varying vec4 v_inst;
varying vec2 v_cell;

void vertex() {
	v_inst = COLOR;
	v_cell = UV;
	float down = step(0.5, v_inst.b);
	vec3 root = MODEL_MATRIX[3].xyz;
	float free_end = mix(1.0 - UV.y, UV.y, down);
	vec3 push = vec3(wind_dir.x, 0.0, wind_dir.y) * sin(wind_phase * 1.5 + root.x * 0.8 + root.z * 0.6) * 0.035 * wind_strength * free_end * free_end;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	// 草叶不按面片受光：往上长的跟地面一起亮暗，挂在崖面上的跟崖面一起亮暗
	vec3 up = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(mix(up, up * 0.6 + vec3(0.0, 0.0, 0.8), down));
	float ux = mix(UV.x, 1.0 - UV.x, step(0.5, v_inst.a));
	UV = vec2((ux + floor(v_inst.r * 8.0 + 0.1)) * 0.125, (UV.y + down) * 0.5);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < 0.5) {
		discard;
	}
	float shade = mix(0.42, 0.72, v_inst.g);
	vec3 g = t.rgb * shade;
	float luma = dot(g, vec3(0.299, 0.587, 0.114));
	// 花：不是绿的像素，不跟着变黄；冬天谢掉
	float petal = step(t.g * 1.12, t.r) + step(0.75, t.b / max(t.g, 0.01)) * step(0.30, t.g);
	petal = clamp(petal, 0.0, 1.0) * (1.0 - step(0.5, season_weights.w));
	vec3 g_autumn = mix(vec3(0.050, 0.050, 0.016), vec3(0.36, 0.315, 0.13), clamp(luma * 4.2, 0.0, 1.0));
	vec3 g_winter = mix(g, vec3(luma) * vec3(1.06, 1.02, 0.94), 0.8);
	vec3 col = g * vec3(1.06, 1.12, 0.82) * season_weights.x + g * season_weights.y + g_autumn * season_weights.z + g_winter * season_weights.w;
	col = mix(col, g, petal);
	float top_part = step(v_cell.y, v_inst.b > 0.5 ? 0.2 : 0.62);
	col = mix(col, vec3(0.56, 0.62, 0.70), top_part * snow_amount * 0.7);
	ALBEDO = col * mix(1.0, 0.75, wetness);
	ROUGHNESS = mix(0.92, 0.5, wetness);
	SPECULAR = 0.15;
}
