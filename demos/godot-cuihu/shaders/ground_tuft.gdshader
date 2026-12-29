shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley;

// 地面上的矮草丛（配合 ground_blend）：MultiMesh 实例，COLOR.r = 图集第几格 / 4，COLOR.g = 明暗，COLOR.b = 是否带花
uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec3 grass_tint : source_color = vec3(1.0);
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
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 push = vec3(wind_dir.x, 0.0, wind_dir.y) * sin(wind_phase * 1.5 + root.x * 0.8 + root.z * 0.6) * 0.022 * wind_strength * (1.0 - UV.y);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(push, 0.0)).xyz;
	// 草叶不按面片受光，跟地面一起亮暗
	NORMAL = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	UV = vec2((UV.x + floor(v_inst.r * 4.0 + 0.1)) * 0.25, UV.y);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < 0.5) {
		discard;
	}
	vec3 g = t.rgb * grass_tint * mix(0.8, 1.2, v_inst.g);
	float luma = dot(g, vec3(0.299, 0.587, 0.114));
	vec3 g_autumn = mix(vec3(0.050, 0.056, 0.016), vec3(0.36, 0.33, 0.135), clamp(luma * 4.6, 0.0, 1.0));
	vec3 g_winter = mix(g, vec3(luma) * vec3(1.05, 1.02, 0.96), 0.8);
	vec3 col = g * vec3(1.06, 1.12, 0.82) * season_weights.x + g * season_weights.y + g_autumn * season_weights.z + g_winter * season_weights.w;
	// 小野花：草尖上零星几个亮点，冬天没有
	vec2 px = floor(v_cell * vec2(32.0, 16.0));
	float dotv = fract(sin(dot(px + floor(v_inst.g * 97.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (v_inst.b > 0.5 && px.y < 11.0 && dotv > 0.55 && season_weights.w < 0.5) {
		col = v_inst.g > 0.5 ? vec3(0.62, 0.47, 0.12) : vec3(0.60, 0.58, 0.50);
	}
	col = mix(col, vec3(0.56, 0.62, 0.70), step(v_cell.y, 0.55) * snow_amount * 0.8);
	ALBEDO = col * mix(1.0, 0.75, wetness);
	ROUGHNESS = mix(0.92, 0.5, wetness);
	SPECULAR = 0.15;
}
