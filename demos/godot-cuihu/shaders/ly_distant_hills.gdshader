shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded, fog_disabled;

// 洛阳城外远山（嵩山/邙山层峦）水墨青黛剪影着色器
// 无贴图（0 pixel-density 违规），通过高度渐变 + 远近分层 + 低饱和秋雾融合消除地平线空洞感。
uniform vec3 base_color : source_color = vec3(0.36, 0.42, 0.44);
uniform vec3 ridge_color : source_color = vec3(0.24, 0.34, 0.42);
uniform vec3 mist_color : source_color = vec3(0.70, 0.72, 0.72);
uniform float height_max = 26.0;
uniform float mist_amount : hint_range(0.0, 1.0) = 0.46;
uniform float fog_band_height = 6.5;

varying float v_world_y;
varying vec3 v_world_normal;
varying float v_world_dist;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_y = wp.y;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world_dist = length(wp.xz);
}

void fragment() {
	float h_t = clamp((v_world_y + 1.0) / max(height_max, 1.0), 0.0, 1.0);
	// 轻微台阶化山脊色阶（国风青绿山水层次，避免塑料光滑渐变）
	float h_step = mix(h_t, floor(h_t * 6.0 + 0.5) / 6.0, 0.38);

	vec3 col = mix(base_color, ridge_color, h_step);

	// 简化侧向暖阳光照（来自东南/西南低斜秋日）
	vec3 sun_dir = normalize(vec3(-0.55, 0.48, 0.68));
	float ndl = clamp(dot(normalize(v_world_normal), sun_dir), 0.0, 1.0);
	float shade = mix(0.84, 1.10, smoothstep(0.15, 0.75, ndl));
	col *= mix(vec3(0.92, 0.96, 1.02), vec3(1.04, 0.98, 0.90), smoothstep(0.15, 0.75, ndl)) * shade;

	// 山脚轻岚薄雾（过渡到地面与天际线）
	float foot_mist = 1.0 - smoothstep(0.0, fog_band_height, max(v_world_y, 0.0));
	// 远距空气透视混合
	float dist_mist = smoothstep(55.0, 118.0, v_world_dist) * mist_amount;
	float total_mist = clamp(foot_mist * 0.52 + dist_mist, 0.0, 0.82);

	ALBEDO = mix(col, mist_color, total_mist);
}
