shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

// 贴地推开的一圈气浪：前沿亮、后面拖一层被风撕开的尾巴（看板 #128）
uniform vec3 ring_color : source_color = vec3(0.86, 0.94, 1.0);
uniform float px_count = 300.0;
uniform float t : hint_range(0.0, 1.0) = 0.0;
uniform float strength = 1.0;
uniform float seed = 0.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = ((floor(UV * px_count) + 0.5) / px_count - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	vec2 q = vec2(cos(a), sin(a));
	float n = vn(q * 6.0 + seed) * 0.6 + vn(q * 17.0 + seed * 2.0) * 0.4;
	float front = t * 0.94 + (n - 0.5) * 0.05;
	float back = front - r;
	float tail = 0.05 + 0.20 * t;
	if (back < 0.0 || back > tail || r > 1.0) discard;
	float k = 1.0 - back / tail;
	float torn = step(0.42 - 0.30 * k, vn(vec2(a * 9.0, r * 34.0 - t * 12.0) + seed));
	float lit = (step(0.86, k) * 1.0 + step(0.45, k) * 0.35 + 0.16) * torn;
	ALBEDO = ring_color * lit * strength * (1.0 - t) * (1.0 - t * 0.4) * 1.5;
}
