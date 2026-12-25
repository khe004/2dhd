shader_type spatial;
render_mode blend_add, depth_draw_always, cull_disabled, unshaded;
// 芯子和芒写深度，天上的星才是清楚的一颗；柔光在 zhenwu_star_halo 里，不写深度

// 一颗星：小圆芯，四道长芒越往外越细，斜着四道短芒，慢慢闪
uniform vec3 star_color : source_color = vec3(1.0, 0.80, 0.36);
uniform float glow : hint_range(0.0, 4.0) = 1.0;
uniform float px_count = 72.0; // 贴片边长 / 0.0175
uniform float phase = 0.0;

float ray(vec2 p, float len, float w) { // 沿 x 方向的一道芒，两头收尖
	float along = clamp(1.0 - abs(p.x) / len, 0.0, 1.0);
	return along * step(abs(p.y), w * along * along + 0.8 / px_count);
}

void fragment() {
	vec2 p = (floor(UV * px_count) + 0.5) / px_count * 2.0 - 1.0;
	float r = length(p);
	float tw = 0.86 + 0.14 * sin(TIME * 5.0 + phase);
	vec2 d = vec2(p.x + p.y, p.x - p.y) * 0.7071;
	float rays = max(ray(p, 0.98 * tw, 0.10), ray(p.yx, 0.98 * tw, 0.10));
	float small = max(ray(d, 0.36, 0.06), ray(d.yx, 0.36, 0.06)) * 0.7;
	float core = 1.0 - smoothstep(0.11, 0.16, r);
	float v = max(core * 1.4, max(rays, small));
	if (v < 0.12 || glow < 0.05) discard;
	ALBEDO = mix(star_color, vec3(1.0, 0.97, 0.88), clamp(core + rays * 0.6, 0.0, 1.0)) * v * glow * tw;
}
