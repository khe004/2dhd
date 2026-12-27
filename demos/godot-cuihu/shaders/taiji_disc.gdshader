shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 太极剑的墨色太极图：先按像素格取整再画，一格是两个场景像素（0.035 m）
uniform float disc_size = 4.4;      // 贴片边长（米），用来算像素格
uniform float reveal : hint_range(0.0, 1.0) = 1.0; // 沿圆周画开
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform float spin = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 1.0; // 太极功脚下只要淡淡一圈
uniform vec3 ink_color : source_color = vec3(0.05, 0.055, 0.075);
uniform vec3 paper_color : source_color = vec3(0.95, 0.96, 0.93);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float px = disc_size / 0.035; // 两个像素一格，远看笔触才成片
	vec2 p = (floor(UV * px) + 0.5) / px * 2.0 - 1.0;
	float r = length(p);
	if (r > 0.99 || alpha_scale <= 0.004) discard;
	float a0 = atan(p.y, p.x);
	float turn = fract(a0 / 6.2831853 + 0.25);
	if (turn > reveal) discard;

	float c = cos(spin); float s = sin(spin);
	vec2 q = mat2(vec2(c, s), vec2(-s, c)) * p;
	float body_r = 0.74;
	vec2 b = q / body_r;
	float br = length(b);
	float grain = vn(q * 26.0);

	vec3 col = paper_color;
	float alpha = 0.0;
	if (br < 1.0) {
		// 阴阳鱼
		float d_up = length(b - vec2(0.0, 0.5));
		float d_dn = length(b + vec2(0.0, 0.5));
		bool dark = b.x < 0.0;
		if (d_up < 0.5) dark = true;
		if (d_dn < 0.5) dark = false;
		if (d_up < 0.15) dark = false;
		if (d_dn < 0.15) dark = true;
		col = dark ? ink_color + grain * 0.05 : paper_color - grain * 0.10;
		alpha = 1.0;
	} else {
		// 外圈一笔墨环，带飞白
		float dry = vn(vec2(atan(q.y, q.x) * 3.0, r * 60.0));
		float ring = smoothstep(0.80, 0.83, r) * (1.0 - smoothstep(0.92, 0.97, r));
		float brush = ring * step(0.34 + 0.30 * smoothstep(0.86, 0.95, r), dry + 0.18);
		alpha = brush;
		col = ink_color;
	}
	// 收势时像墨迹化开一样一块块散掉，不做半透明淡出（半透明会把远处的灯光透出来）
	if (vn(q * 13.0 + 7.0) * 0.8 + h21(floor(UV * px)) * 0.2 > alpha_scale * 1.02) discard;
	if (alpha < 0.10) discard;
	ALBEDO = col;
	ALPHA = alpha * strength;
}
