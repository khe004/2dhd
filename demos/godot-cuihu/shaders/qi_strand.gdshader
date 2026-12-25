shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 太极功绕身的一缕气：两头尖、中间圆，边缘被风啃碎，尾巴散成一段一段。UV.x 沿气走的路，UV.y 横跨
uniform vec3 body_color : source_color = vec3(0.95, 0.96, 0.93);
uniform vec3 edge_color : source_color = vec3(0.70, 0.78, 0.84);
uniform float head : hint_range(0.0, 1.5) = 0.0;
uniform float tail_len = 0.6;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform vec2 px_count = vec2(420.0, 8.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = (floor(UV * px_count) + 0.5) / px_count;
	float t = (head - uv.x) / tail_len; // 0 在气头，1 在尾
	if (t < 0.0 || t > 1.0) discard;
	float n = vn(vec2((uv.x - TIME * 0.25) * 34.0 + seed, uv.y * 2.0 + seed));
	float width = smoothstep(0.0, 0.16, t) * (1.0 - t) * (0.70 + 0.55 * n);
	float v = abs(uv.y - 0.5) * 2.0;
	if (v > width || n < smoothstep(0.40, 1.0, t) * 0.85 || h21(floor(UV * px_count / 2.0)) >= alpha_scale) discard;
	ALBEDO = mix(body_color, edge_color, step(0.55, v / max(width, 0.01)));
	ALPHA = 1.0;
}
