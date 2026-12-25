shader_type spatial;
// 被遮挡时的角色剪影（HD-2D 常见的"透视"）：只在角色被前面的建筑挡住的像素上画（depth_test_inverted），
// 没被挡的部分完全不画，所以平时看不出来。挂在角色精灵材质的 next_pass 上，UV / 帧号和本体同步。
render_mode unshaded, blend_mix, depth_draw_never, depth_test_inverted, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec2 grid_size = vec2(4.0, 4.0);
uniform vec2 frame_coords = vec2(0.0, 0.0);
uniform float alpha_scissor_threshold = 0.5;
uniform vec4 silhouette_color : source_color = vec4(0.52, 0.70, 0.72, 0.42);
uniform float outline_boost = 0.22;

#include "res://shaders/sprite_breath.gdshaderinc"

void vertex() {
	// 和 pixel_sprite_normal 一样的 Y 轴锁定 billboard
	vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
	vec3 forward = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 right = normalize(cross(up, forward));
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float sz = length(MODEL_MATRIX[2].xyz);
	mat4 billboard_model = mat4(vec4(right * sx, 0.0), vec4(up * sy, 0.0), vec4(forward * sz, 0.0), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard_model;
}

// 只在当前帧格子里采样，描边不会读到图集里相邻帧的像素
float cell_alpha(vec2 uv, vec2 cell_min, vec2 cell_max) {
	if (uv.x < cell_min.x || uv.x > cell_max.x || uv.y < cell_min.y || uv.y > cell_max.y) {
		return 0.0;
	}
	return texture(albedo_tex, uv).a;
}

void fragment() {
	vec2 cell_uv = breathe(clamp(UV, vec2(0.0005), vec2(0.9995)), vec2(textureSize(albedo_tex, 0)) / grid_size);
	vec2 sheet_uv = (frame_coords + cell_uv) / grid_size;
	float a = texture(albedo_tex, sheet_uv).a;
	if (a < alpha_scissor_threshold) {
		discard;
	}
	// 1px 描边加亮：四邻有透明像素的算轮廓
	vec2 texel = 1.0 / vec2(textureSize(albedo_tex, 0));
	float edge = 0.0;
	vec2 cmin = frame_coords / grid_size;
	vec2 cmax = (frame_coords + vec2(1.0)) / grid_size;
	edge += step(cell_alpha(sheet_uv + vec2(texel.x, 0.0), cmin, cmax), alpha_scissor_threshold);
	edge += step(cell_alpha(sheet_uv - vec2(texel.x, 0.0), cmin, cmax), alpha_scissor_threshold);
	edge += step(cell_alpha(sheet_uv + vec2(0.0, texel.y), cmin, cmax), alpha_scissor_threshold);
	edge += step(cell_alpha(sheet_uv - vec2(0.0, texel.y), cmin, cmax), alpha_scissor_threshold);
	float is_edge = clamp(edge, 0.0, 1.0);
	ALBEDO = silhouette_color.rgb + vec3(outline_boost) * is_edge;
	ALPHA = clamp(silhouette_color.a + 0.3 * is_edge, 0.0, 1.0);
}
