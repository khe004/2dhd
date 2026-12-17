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
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX) * mat3(right, up, forward);

	// Explicit OpenGL tangent basis (+X right, +Y up, +Z toward viewer)
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 1.0, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	vec2 cell_uv = clamp(UV, vec2(0.0005), vec2(0.9995));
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
}
