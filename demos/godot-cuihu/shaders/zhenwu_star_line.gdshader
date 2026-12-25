shader_type spatial;
render_mode blend_add, depth_draw_always, cull_disabled, unshaded;

// 北斗的连线：两像素宽的细线，光点沿着线往前走。UV.x 从上一颗到下一颗
uniform vec3 line_color : source_color = vec3(1.0, 0.72, 0.22);
uniform float draw : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform vec2 px_count = vec2(90.0, 8.0);

void fragment() {
	vec2 uv = (floor(UV * px_count) + 0.5) / px_count;
	if (uv.x > draw) discard;
	float v = abs(uv.y - 0.5) * px_count.y; // 离中线几个像素
	float ends = 0.55 + 0.45 * pow(abs(uv.x * 2.0 - 1.0), 2.0); // 靠近星的地方亮
	float bead = smoothstep(0.80, 1.0, fract(uv.x * px_count.x / 60.0 - TIME * 1.1));
	if (v > 1.0 || alpha_scale < 0.02) discard;
	ALBEDO = mix(line_color * 0.70 * ends, vec3(1.0, 0.95, 0.80), bead) * alpha_scale;
}
