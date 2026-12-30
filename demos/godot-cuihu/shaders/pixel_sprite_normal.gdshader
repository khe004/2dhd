shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_nearest, repeat_disable;
uniform vec2 grid_size = vec2(4.0, 4.0);
uniform vec2 frame_coords = vec2(0.0, 0.0);
uniform float alpha_scissor_threshold : hint_range(0.0, 1.0) = 0.5;
uniform float normal_depth : hint_range(0.0, 2.5) = 1.05;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform float specular_val : hint_range(0.0, 1.0) = 0.12;
uniform bool invert_normal_y = false;
uniform float feet_offset = 0.7875; // 图的中心离脚底多高（米）
uniform float shadow_push = 0.35; // metres; about half a body width

// Layer D: 1px Pixel-Aligned Pulsing HDR Qi Contour Rim Glow (strictly clamped inside active cell!)
uniform float qi_glow_strength : hint_range(0.0, 2.5) = 0.0;
uniform vec3 qi_glow_color : source_color = vec3(0.28, 0.94, 1.00);
uniform float qi_pulse_phase = 0.0;

// v8.1 Combat Impact Hit-Flash (default 0.0 -> zero impact on existing scenes!)
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec3 hit_flash_color : source_color = vec3(1.00, 0.99, 0.96);

#include "res://shaders/sprite_breath.gdshaderinc"

void vertex() {
	// Y-axis fixed billboard facing active view (camera or shadow-caster light)
	vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
	vec3 forward = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, forward));

	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	mat4 billboard_model = mat4(
		vec4(right * sx, 0.0),
		vec4(up * sy, 0.0),
		vec4(forward * sz, 0.0),
		MODEL_MATRIX[3]
	);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard_model;
	if (PROJECTION_MATRIX[3][3] > 0.5) {
		// Only the sun's shadow pass is orthographic here; an orthographic Camera3D would hit this branch too.
		// Sun shadow pass: this quad faces the sun and crosses the camera-facing one on the
		// character's centre line, so half the body would shade itself. Push the caster away along the ray:
		// the shadow on the ground stays where it is.
		// 战斗里镜头抬高时人会被补高（sy 比 sx 大），影子不跟着变长：按原来的高矮、脚底不动来投。
		billboard_model[1] = vec4(up * min(sx, sy), 0.0);
		billboard_model[3].y -= feet_offset * max(sy - sx, 0.0);
		MODELVIEW_MATRIX = VIEW_MATRIX * billboard_model;
		MODELVIEW_MATRIX[3].z -= shadow_push * min(sx, sy);
	}
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);

	// Explicit OpenGL tangent basis (+X right, +Y up, +Z toward viewer)
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float sample_cell_alpha(vec2 uv_probe, vec2 cell_orig, vec2 cell_end, vec2 cell_min, vec2 cell_max) {
	// Strict cell-boundary guard: never sample across neighboring animation frames!
	if (uv_probe.x < cell_orig.x || uv_probe.x > cell_end.x || uv_probe.y < cell_orig.y || uv_probe.y > cell_end.y) {
		return 0.0;
	}
	return texture(albedo_tex, clamp(uv_probe, cell_min, cell_max)).a;
}

void fragment() {
	vec2 cell_uv = breathe(clamp(UV, vec2(0.0005), vec2(0.9995)), vec2(textureSize(albedo_tex, 0)) / grid_size);
	vec2 sheet_uv = (frame_coords + cell_uv) / grid_size;

	vec4 albedo = texture(albedo_tex, sheet_uv);
	ALPHA = albedo.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	ALBEDO = albedo.rgb;

	vec3 n_sample = texture(normal_tex, sheet_uv).rgb;
	if (invert_normal_y) {
		n_sample.g = 1.0 - n_sample.g;
	}
	NORMAL_MAP = n_sample;
	NORMAL_MAP_DEPTH = normal_depth;
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
	METALLIC = 0.0;

	// Crisp 1px silhouette contour Qi rim emission strictly inside active cell bounds
	if (qi_glow_strength > 0.002 && albedo.a >= alpha_scissor_threshold) {
		vec2 tex_size = vec2(textureSize(albedo_tex, 0));
		vec2 texel = 1.0 / max(tex_size, vec2(1.0));
		vec2 cell_orig = frame_coords / grid_size;
		vec2 cell_end = (frame_coords + vec2(1.0)) / grid_size;
		vec2 cell_min = cell_orig + texel * 0.5;
		vec2 cell_max = cell_end - texel * 0.5;

		float a_l = sample_cell_alpha(sheet_uv - vec2(texel.x, 0.0), cell_orig, cell_end, cell_min, cell_max);
		float a_r = sample_cell_alpha(sheet_uv + vec2(texel.x, 0.0), cell_orig, cell_end, cell_min, cell_max);
		float a_u = sample_cell_alpha(sheet_uv - vec2(0.0, texel.y), cell_orig, cell_end, cell_min, cell_max);
		float a_d = sample_cell_alpha(sheet_uv + vec2(0.0, texel.y), cell_orig, cell_end, cell_min, cell_max);

		float min_nb = min(min(a_l, a_r), min(a_u, a_d));
		float is_rim = 1.0 - step(alpha_scissor_threshold, min_nb);

		// Subtle rising wave pulse along silhouette; keep interior face/robe completely crisp!
		float h_up = 1.0 - cell_uv.y;
		float pulse = 0.82 + 0.18 * sin(qi_pulse_phase * 5.0 - h_up * 10.5);
		float lower_lift = mix(1.12, 0.92, h_up);
		float rim_emit = is_rim * qi_glow_strength * pulse * lower_lift * 1.18;
		// Ultra-subtle lower-hem qi bounce ONLY (zero washout on chest/face!)
		float robe_under_sheen = (1.0 - smoothstep(0.08, 0.36, h_up)) * 0.025 * qi_glow_strength * pulse;
		EMISSION = qi_glow_color * (rim_emit + robe_under_sheen);
	}

	// Crisp pure-white combat impact flash (~0.09s)
	if (hit_flash > 0.002 && albedo.a >= alpha_scissor_threshold) {
		ALBEDO = mix(ALBEDO, hit_flash_color, hit_flash);
		EMISSION += hit_flash_color * (hit_flash * 1.48);
	}
}
