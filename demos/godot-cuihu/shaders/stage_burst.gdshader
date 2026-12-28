shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// 两股真气撞在一起的那团光：中间白，左右各染一边的颜色，四面炸着尖刺，不停地变（看板 #128）
uniform vec3 left_color : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 right_color : source_color = vec3(0.36, 0.72, 1.0);
uniform float px_count = 120.0;
uniform float power : hint_range(0.0, 2.0) = 0.0;
uniform float energy = 1.8;

float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
float n1(float p) { float i = floor(p); float f = fract(p); return mix(h11(i), h11(i + 1.0), f * f * (3.0 - 2.0 * f)); }

void fragment() {
	vec2 p = ((floor(UV * px_count) + 0.5) / px_count - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) / TAU + 0.5;
	float tick = floor(TIME * 16.0); // 一格一格地跳，像手画的
	float spike = pow(n1(a * 22.0 + h11(tick) * 90.0), 3.0) * (1.0 - abs(fract(a * 22.0) - 0.5) * 0.7);
	float lens = 1.0 - abs(p.y) * 0.25;
	float edge = (0.20 + 0.62 * spike) * power * lens * (0.85 + 0.25 * h11(tick + 7.0));
	float d = 1.0 - r / max(edge, 0.001);
	if (d <= 0.0) discard;
	vec3 side = p.x + (h11(floor(UV.y * 30.0) + tick) - 0.5) * 0.12 < 0.0 ? left_color : right_color;
	ALBEDO = (d > 0.45 ? vec3(1.0) : mix(side, vec3(1.0), step(0.25, d) * 0.45)) * energy;
	ALPHA = 1.0;
}
