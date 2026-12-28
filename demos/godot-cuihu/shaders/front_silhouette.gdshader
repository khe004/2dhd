shader_type spatial;
render_mode depth_draw_opaque, cull_disabled, unshaded, fog_disabled, shadows_disabled;

// 贴近镜头的压黑剪影（看板 #127）：松枝、竹叶、草石，当画框用。写深度，近处景深才会把它虚掉。
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.02; // 梢头摆多少米
uniform float seed = 0.0;
uniform float flip = 1.0;
uniform float root_at_top = 1.0; // 1 从上面垂下来，0 从地里长出来

void vertex() {
	float tip = mix(1.0 - UV.y, UV.y, root_at_top);
	VERTEX.x += sin(TIME * 0.9 + seed + UV.x * 2.0) * sway * tip;
	VERTEX.y += sin(TIME * 0.7 + seed * 1.7) * sway * 0.4 * tip;
}

void fragment() {
	vec4 t = texture(albedo_tex, vec2(flip > 0.0 ? UV.x : 1.0 - UV.x, UV.y));
	ALBEDO = t.rgb * tint;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
