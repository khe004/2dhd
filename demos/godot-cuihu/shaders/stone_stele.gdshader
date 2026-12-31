shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 开碑手：对手身后立起的石碑虚影，分成一块块。UV 是整块碑上的位置，UV2 是到这一块边上的距离（米）
uniform vec2 size_m = vec2(2.9, 4.6);
uniform vec3 stone : source_color = vec3(0.30, 0.31, 0.32);
uniform vec3 glow : source_color = vec3(1.0, 0.72, 0.26);
uniform vec2 hit_at = vec2(0.5, 0.70); // 掌印打在哪
uniform sampler2D palm_tex : source_color, filter_nearest, repeat_disable;
uniform vec2 palm_m = vec2(1.0, 1.0);
uniform float palm : hint_range(0.0, 1.0) = 0.0; // 掌印亮多少
uniform float crack : hint_range(0.0, 1.5) = 0.0; // 裂到多远
uniform float heat : hint_range(0.0, 1.0) = 1.0; // 石缝里的光还剩多少
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 cell = floor(UV * size_m / 0.035);
	vec2 m = (cell + 0.5) * 0.035; // 米，左上角是零
	vec2 c = vec2(m.x - size_m.x * 0.5, m.y);
	float half_w = size_m.x * 0.5;
	// 碑头圆，碑座宽
	float body = half_w * 0.86;
	float top = body - 0.10;
	float w = c.y < top ? sqrt(max(0.0, body * body - (top - c.y) * (top - c.y))) : body;
	bool base = c.y > size_m.y - 0.55;
	w = base ? half_w : w;
	if (abs(c.x) > w || h21(floor(cell / 2.0)) < dissolve) discard;
	float n = vn(m * 3.0) * 0.6 + vn(m * 11.0 + 7.0) * 0.4;
	float shade = floor((0.62 + 0.55 * n) * 6.0 + 0.5) / 6.0;
	float in_edge = w - abs(c.x);
	vec3 col = stone * shade;
	if (in_edge < 0.07 || (base && c.y < size_m.y - 0.48)) col *= 1.55; // 受光的边
	else if (!base && in_edge > 0.20 && in_edge < 0.26 && c.y > top * 0.75) col *= 0.55; // 碑心一圈边框
	else if (!base && in_edge < 0.13) col *= 0.70;
	float far = length((m / size_m - hit_at) * size_m) / size_m.y;
	float open = smoothstep(0.0, 0.12, crack - far); // 裂缝从掌印往外爬
	float rough = vn(m * 2.3 + 3.0); // 有的地方裂得宽，有的地方只有一丝
	float line = step(UV2.x, mix(0.012, 0.075, smoothstep(0.35, 0.80, rough)) * open * (1.15 - 0.55 * min(far, 1.0))) * step(0.01, open);
	float halo = (1.0 - smoothstep(0.0, 0.22 * rough + 0.02, UV2.x)) * open;
	vec2 pu = (m - hit_at * size_m) / palm_m + 0.5;
	float hand = pu.x < 0.0 || pu.x > 1.0 || pu.y < 0.0 || pu.y > 1.0 ? 0.0 : step(0.5, texture(palm_tex, pu).a);
	vec3 seam = mix(vec3(0.05, 0.045, 0.04), glow * 1.5, heat); // 光灭了只剩黑缝
	col = mix(col, glow * 0.75, halo * 0.45 * heat);
	col = mix(col, seam, line);
	// 掌印是陷进去的：印子里头亮，外面一圈压暗，手指才分得清
	vec2 px = 0.05 / palm_m;
	float near = 0.0;
	for (int i = 0; i < 8; i++) {
		vec2 q = pu + px * vec2(cos(float(i) * 0.785), sin(float(i) * 0.785));
		near = max(near, step(0.5, texture(palm_tex, clamp(q, 0.0, 1.0)).a));
	}
	col = mix(col, stone * 0.28, near * (1.0 - hand) * palm);
	col = mix(col, mix(stone * 0.25, glow * (1.15 + 0.5 * n), heat), hand * palm);
	ALBEDO = col;
}
