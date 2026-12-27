shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 绕身的剑圈：一笔毛笔弧，头浓尾枯。UV.x 沿弧长，UV.y 横跨笔宽
uniform vec3 stroke_color : source_color = vec3(0.05, 0.055, 0.075);
uniform vec3 edge_color : source_color = vec3(0.95, 0.97, 1.0);
uniform float head : hint_range(0.0, 1.5) = 1.0; // 笔头走到哪
uniform float tail_len = 0.8;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
uniform vec2 px_count = vec2(300.0, 16.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = (floor(UV * px_count) + 0.5) / px_count;
	float t = (head - uv.x) / max(tail_len, 0.01); // 0 在笔头，1 在笔尾
	if (t < 0.0 || t > 1.0 || alpha_scale <= 0.004) discard;
	float v = abs(uv.y - 0.5) * 2.0;
	float width = smoothstep(0.0, 0.06, t) * mix(1.0, 0.30, t);
	if (v > width) discard;
	float dry = vn(vec2(uv.x * 14.0 + seed, uv.y * 16.0 + seed * 3.0));
	if (dry < smoothstep(0.35, 1.0, t) * 0.78) discard; // 越往后越枯
	float rim = step(0.62, v / max(width, 0.01)) * (1.0 - t * 0.7);
	ALBEDO = mix(stroke_color, edge_color, rim);
	ALPHA = alpha_scale * (1.0 - t * 0.45);
}
