shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 梯云纵踩的一朵云：几个圆叠出来，上亮下暗，散的时候从边上缺掉
uniform vec3 top_color : source_color = vec3(1.0, 0.94, 0.86);
uniform vec3 bottom_color : source_color = vec3(0.98, 0.58, 0.34);
uniform float grow : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform vec2 px_count = vec2(84.0, 42.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec2 px = floor(UV * px_count);
	vec2 p = (px + 0.5) / px_count * 2.0 - 1.0;
	p.x *= 2.0; // 宽是高的两倍
	p.y = -p.y;
	float k = 0.35 + 0.65 * grow;
	float d = 9.0;
	d = min(d, length((p - vec2(0.0, 0.10) * k) / k) - 0.66);
	d = min(d, length((p - vec2(-0.72, -0.16) * k) / k) - 0.48);
	d = min(d, length((p - vec2(0.76, -0.12) * k) / k) - 0.52);
	d = min(d, length((p - vec2(1.34, -0.36) * k) / k) - 0.28);
	d = min(d, length((p - vec2(-1.28, -0.38) * k) / k) - 0.27);
	if (d > 0.0 || p.y < -0.62 * k) discard;
	if (h21(floor(px / 3.0) + seed) < dissolve) discard;
	float lit = clamp((p.y / k + 0.55) * 0.75 - d * 0.35, 0.0, 1.0);
	lit = floor(lit * 4.0 + 0.5) / 4.0;
	ALBEDO = mix(bottom_color, top_color, lit);
	ALPHA = 0.94;
}
