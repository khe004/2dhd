shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, fog_disabled, shadows_disabled;

// 分层远景（看板 #127）：远山、山寨、云海的贴图。不受光照和雾影响，亮度和雾色由 FarVista 每帧按当时的天光给，
// 四季、昼夜、阴晴、演出压暗都会跟着变。越远的层 haze 越大，颜色越靠近天边。
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec3 light = vec3(1.0);
uniform vec3 haze_color : source_color = vec3(0.7, 0.78, 0.76);
uniform float haze : hint_range(0.0, 1.0) = 0.4;
uniform float foot_haze : hint_range(0.0, 1.0) = 0.5; // 山脚比山头多沉多少雾
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
uniform vec2 tiles = vec2(1.0, 1.0);
uniform float offset = 0.0;
uniform float drift = 0.0; // 每秒飘过几张贴图宽，云用

void fragment() {
	vec2 uv = vec2(UV.x * tiles.x + offset + TIME * drift, UV.y);
	vec4 t = texture(albedo_tex, uv);
	float h = clamp(haze + foot_haze * smoothstep(0.35, 1.0, UV.y), 0.0, 1.0);
	ALBEDO = mix(t.rgb * light, haze_color, h);
	// 整片左右两头收掉，不露出贴图的边
	float side = tiles.x > 1.0 ? smoothstep(0.0, 0.06, UV.x) * smoothstep(1.0, 0.94, UV.x) : 1.0;
	ALPHA = t.a * opacity * side;
}
