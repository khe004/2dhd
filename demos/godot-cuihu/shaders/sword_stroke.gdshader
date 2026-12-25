shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 一笔剑光：UV.x 沿剑路，UV.y 横跨笔宽。芯子亮、边上是本色；cloud 越大越像云，边缘被啃得越碎
uniform vec3 core_color : source_color = vec3(1.0);
uniform vec3 mid_color : source_color = vec3(0.4, 0.8, 1.0);
uniform float energy = 1.6;
uniform float head : hint_range(0.0, 2.5) = 1.0; // 笔头走到哪
uniform float tail_len = 0.9;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform float cloud : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform vec2 px_count = vec2(160.0, 24.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	if (alpha_scale <= 0.004) discard;
	vec2 uv = (floor(UV * px_count) + 0.5) / px_count;
	float t = (head - uv.x) / max(tail_len, 0.01); // 0 在笔头，1 在笔尾
	if (t < 0.0 || t > 1.0) discard;
	float v = abs(uv.y - 0.5) * 2.0;
	float n = vn(vec2(uv.x * 11.0 + seed - TIME * 0.6 * cloud, uv.y * 3.0 + seed * 3.0)) * 0.65
		+ vn(vec2(uv.x * 27.0 + seed, uv.y * 7.0 - TIME * cloud)) * 0.35;
	float ends = smoothstep(0.0, 0.10, uv.x) * (1.0 - smoothstep(0.86, 1.0, uv.x)); // 两头收尖
	float width = smoothstep(0.0, 0.10, t) * mix(1.0, 0.25, t * (1.0 - cloud)) * ends;
	width *= 1.0 - cloud * n * 0.75;
	if (v > width) discard;
	if (n < smoothstep(0.45, 1.0, t) * 0.8) discard; // 尾巴散开
	float k = 1.0 - v / max(width, 0.01); // 1 在芯子
	k = floor(k * 4.0 + 0.5) / 4.0;
	ALBEDO = mix(mid_color, core_color * energy, smoothstep(0.25, 0.85, k));
	ALPHA = alpha_scale * mix(0.45, 1.0, k) * (1.0 - t * 0.35);
}
