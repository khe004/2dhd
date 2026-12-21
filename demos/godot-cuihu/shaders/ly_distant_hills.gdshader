shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, fog_disabled;

// 洛阳城外远山（嵩山/邙山层峦）国风青黛水墨剪影着色器
// 无贴图（0 pixel-density 违规），叠加世界空间粗像素皴擦肌理 + 脊线层次色阶 + 阴阳坡侧逆暖阳 + 山岚雾带，
// 让远山告别光滑塑料大三角锥，与城内 HD-2D 像素质感自然衔接。
uniform vec3 base_color : source_color = vec3(0.42, 0.46, 0.46);
uniform vec3 ridge_color : source_color = vec3(0.24, 0.33, 0.41);
uniform vec3 mist_color : source_color = vec3(0.69, 0.72, 0.73);
uniform float height_max = 22.0;
uniform float mist_amount : hint_range(0.0, 1.0) = 0.46;
uniform float fog_band_height = 6.5;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_world_dist;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_dist = length(wp.xz);
}

void fragment() {
	// 粗像素化世界坐标采样（贴合 HD-2D 颗粒度，消除塑料光滑感）
	vec2 q_xz = floor(v_world_pos.xz * 0.75) / 0.75;
	float q_y = floor(v_world_pos.y * 1.10) / 1.10;
	float brush_coarse = value_noise(q_xz * 0.14 + vec2(q_y * 0.08, 0.0));
	float brush_fine = value_noise(q_xz * 0.42 + vec2(0.0, q_y * 0.35));
	float tex_grain = (brush_coarse * 0.65 + brush_fine * 0.35) - 0.5;

	float h_t = clamp((v_world_pos.y + 0.8 + tex_grain * 1.35) / max(height_max, 1.0), 0.0, 1.0);
	// 国风青黛色阶层染（4~5 层轻台阶，山腰偏灰青、脊线偏黛青）
	float h_step = mix(h_t, floor(h_t * 5.0 + 0.5) / 5.0, 0.48);
	vec3 col = mix(base_color, ridge_color, h_step);

	// 侧向暖阳光照（对齐洛阳低斜暖阳 (-31, -70)），强化阴阳坡与冲沟起伏
	vec3 n = normalize(v_world_normal);
	vec3 sun_dir = normalize(vec3(-0.78, 0.46, 0.42));
	float ndl = clamp(dot(n, sun_dir), 0.0, 1.0);
	float lit_band = mix(smoothstep(0.10, 0.78, ndl), floor(smoothstep(0.08, 0.82, ndl) * 3.0 + 0.5) / 3.0, 0.32);
	vec3 shadow_tint = vec3(0.84, 0.90, 0.98);
	vec3 sun_tint = vec3(1.06, 0.97, 0.86);
	col *= mix(shadow_tint, sun_tint, lit_band) * mix(0.78, 1.10, lit_band);

	// 陡峭山脊岩面微显石青暖灰，缓坡略沉郁（增强山体笔触与层叠山麓感）
	float slope = clamp(1.0 - n.y, 0.0, 1.0);
	float strata = smoothstep(0.42, 0.74, brush_coarse + slope * 0.25);
	col = mix(col, col * vec3(1.06, 1.03, 0.98), strata * 0.26);
	col *= 1.0 + tex_grain * 0.14;

	// 山脊上缘轻描淡写一点天光轮廓（分离前后山层）
	float crest_rim = smoothstep(0.60, 0.96, h_t) * (1.0 - slope * 0.55);
	col = mix(col, mix(col, mist_color, 0.38), crest_rim * 0.28);

	// 山脚轻岚薄雾 + 山腰横岚带 + 远距空气透视
	float foot_mist = 1.0 - smoothstep(0.0, fog_band_height, max(v_world_pos.y, 0.0));
	float band_noise = value_noise(vec2(v_world_pos.x * 0.06, v_world_pos.z * 0.06));
	float valley_band = exp(-pow((v_world_pos.y - fog_band_height * 0.92) / 2.8, 2.0)) * (0.14 + 0.18 * band_noise);
	float dist_mist = smoothstep(58.0, 128.0, v_world_dist) * mist_amount;
	float total_mist = clamp(foot_mist * 0.54 + valley_band + dist_mist, 0.0, 0.82);

	ALBEDO = mix(col, mist_color, total_mist);
}
