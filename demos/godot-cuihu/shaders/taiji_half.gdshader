shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 立在人身后的半边太极剑气：鱼身加外缘几笔飞白。写深度，免得被景深糊掉
#include "res://shaders/taiji_half_shape.gdshaderinc"

uniform float quad_size = 7.0;  // 贴片边长（米）
uniform float radius = 2.3;     // 太极半径（米）
uniform float spin = 0.0;
uniform float sweep : hint_range(0.0, 1.0) = 1.0; // 鱼身从头扫到尾
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform vec3 body_color : source_color = vec3(1.0);
uniform vec3 rim_color : source_color = vec3(0.62, 0.74, 1.0);
uniform float energy = 1.0;     // 大于 1 会泛光
uniform float strokes = 1.0;    // 外缘飞白，0 不画

void fragment() {
	if (alpha_scale <= 0.004) discard;
	float px = quad_size / 0.035;
	vec2 g = floor(UV * px);
	vec2 p = ((g + 0.5) / px - 0.5) * vec2(1.0, -1.0) * quad_size / radius;
	vec2 q = turn(p, spin);
	float r = length(q);
	float ang = fract(atan(q.y, -q.x) / 6.2831853 + 0.28); // 0 在鱼尾
	float d = fish_sd(q) + (vn(q * 9.0) - 0.5) * 0.05 * smoothstep(0.55, 1.0, r);
	bool hit = d < 0.0 && (ang < sweep || r < 0.12);
	vec3 col = mix(body_color, rim_color, smoothstep(-0.07, 0.0, d) * 0.55);
	if (!hit && strokes > 0.0 && r > 1.03 && r < 1.42 && ang < min(sweep, 0.62)) {
		float k = (r - 1.03) / 0.39;
		float dry = vn(vec2(ang * 9.0, r * 34.0)) * 0.75 + vn(vec2(ang * 40.0, r * 60.0)) * 0.25;
		float taper = sin(clamp(ang / 0.62, 0.0, 1.0) * 3.14159);
		hit = dry * taper * strokes > 0.30 + k * 0.42;
		col = mix(body_color, rim_color, 0.25 + k * 0.75);
	}
	if (!hit) discard;
	if (vn(q * 7.0 + 3.0) * 0.8 + h21(g) * 0.2 > alpha_scale * 1.02) discard; // 一块块散开
	ALBEDO = col * energy;
}
