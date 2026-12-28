shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded, shadows_disabled, fog_disabled;
// 写深度：不写的话会跟着背后的远景一起被景深糊掉

// 一道横着推出去的真气（看板 #128）。UV.x 从掌心（0）到对撞的地方（1），UV.y 横跨。按像素格取整，分三档颜色
uniform vec3 core_color : source_color = vec3(1.0, 0.96, 0.84);
uniform vec3 body_color : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 edge_color : source_color = vec3(0.72, 0.24, 0.06);
uniform vec2 px_count = vec2(80.0, 60.0);
uniform float power : hint_range(0.0, 1.5) = 0.0;
uniform float seed = 0.0;
uniform float energy = 1.7;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = (floor(UV * px_count) + 0.5) / px_count;
	float x = uv.x;
	float run = TIME * 5.5;
	float wave = (vn(vec2(x * 5.0 - run, seed)) - 0.5) * 0.30 * smoothstep(0.0, 0.4, x);
	float v = abs((uv.y - 0.5) * 2.0 - wave);
	// 掌心细，中段鼓，到对撞处散开成一片
	float flare = mix(0.16, 0.42, smoothstep(0.0, 0.55, x)) + 0.52 * smoothstep(0.72, 1.0, x);
	float n = vn(vec2(x * 11.0 - run * 2.2, uv.y * 9.0 + seed)) * 0.65 + vn(vec2(x * 26.0 - run * 4.0, uv.y * 20.0 + seed)) * 0.35;
	float w = flare * power * (0.45 + 0.9 * n);
	float d = 1.0 - v / max(w, 0.001);
	if (d <= 0.0 || (d < 0.28 && n < 0.46)) discard;
	vec3 c = d > 0.62 ? core_color : (d > 0.26 ? body_color : edge_color);
	ALBEDO = c * energy * (d > 0.62 ? 1.25 : 1.0);
	ALPHA = 1.0;
}
