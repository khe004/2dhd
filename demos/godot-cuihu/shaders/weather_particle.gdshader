shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, skip_vertex_transform;

#include "res://shaders/roof_map.gdshaderinc"

uniform sampler2D particle_tex : source_color, filter_nearest, repeat_disable;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);

// 0.0 = standard camera-facing billboard (snow, petals, catkins, maple leaves)
// 1.0 = cylindrical billboard aligned to wind-slanted rain velocity vector fall_dir
uniform float align_to_fall_dir = 0.0;
uniform vec3 fall_dir = vec3(0.24, -0.96, 0.12);

// Shelter discard box: rain & snow never fall inside the cozy dry teahouse interior!
uniform float enable_shelter_discard = 1.0;
uniform vec3 shelter_min = vec3(1.85, -2.0, -3.35);
uniform vec3 shelter_max = vec3(6.55, 3.40, 0.25);

varying vec3 v_world_pos;
varying vec4 v_color;

void vertex() {
	v_color = COLOR;
	vec3 p_center = MODEL_MATRIX[3].xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);

	vec3 world_pos;
	if (align_to_fall_dir > 0.5) {
		// Cylindrical velocity-aligned streak: always faces camera horizontally, always tilts along fall_dir
		vec3 up_axis = normalize(-fall_dir);
		vec3 to_cam = normalize(CAMERA_POSITION_WORLD - p_center);
		vec3 right_axis = cross(up_axis, to_cam);
		float rlen = length(right_axis);
		right_axis = (rlen > 0.001) ? (right_axis / rlen) : vec3(1.0, 0.0, 0.0);
		world_pos = p_center + right_axis * (VERTEX.x * sx) + up_axis * (VERTEX.y * sy);
	} else {
		// Crisp camera-facing billboard preserving particle 2D spin from MODEL_MATRIX
		vec3 cam_r = normalize(INV_VIEW_MATRIX[0].xyz);
		vec3 cam_u = normalize(INV_VIEW_MATRIX[1].xyz);
		// Extract gentle Z roll angle from particle transform if any
		float ang = atan(MODEL_MATRIX[0].y, MODEL_MATRIX[0].x);
		float c = cos(ang);
		float s = sin(ang);
		vec2 rv = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
		world_pos = p_center + cam_r * (rv.x * sx) + cam_u * (rv.y * sy);
	}

	v_world_pos = world_pos;
	VERTEX = (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz;
}

void fragment() {
	if (enable_shelter_discard > 0.5) {
		if (v_world_pos.x >= shelter_min.x && v_world_pos.x <= shelter_max.x
			&& v_world_pos.z >= shelter_min.z && v_world_pos.z <= shelter_max.z
			&& v_world_pos.y <= shelter_max.y) {
			discard;
		}
		if (under_roof(v_world_pos) > 0.5) {
			discard;
		}
	}
	vec4 tex = texture(particle_tex, UV);
	float a = tex.a * tint_color.a * v_color.a;
	if (a < 0.04) {
		discard;
	}
	vec3 lin_vcol = pow(max(v_color.rgb, vec3(0.0)), vec3(2.2));
	ALBEDO = tex.rgb * tint_color.rgb * lin_vcol;
	ALPHA = a;
}
