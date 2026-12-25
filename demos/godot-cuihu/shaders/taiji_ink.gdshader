shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;
// 写深度：景深按深度虚化，不写的话会跟着远景一起糊掉

// 太极拳的太极：阳鱼白里透紫、发亮，阴鱼是墨；外圈的墨被甩出去。
// 贴片大小不变，只变 radius，一格始终是两个场景像素（0.035 米）
uniform float size_m = 10.0;
uniform float radius = 1.5;  // 太极半径（米）
uniform float spin = 0.0;
uniform float reveal : hint_range(0.0, 1.0) = 0.0; // 一笔笔绕着显出来
uniform float splash : hint_range(0.0, 1.0) = 0.0; // 外圈的墨甩出去多远
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 1.0;
uniform vec3 ink_color : source_color = vec3(0.030, 0.028, 0.045);
uniform vec3 yang_color : source_color = vec3(0.90, 0.88, 1.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}
// 绕一圈接得上的噪声：角度换成圆上的点
float ring_noise(float a, float k, float v) { return vn(vec2(cos(a), sin(a)) * k + vec2(v, v * 1.7) + 40.0); }

void fragment() {
	vec2 cell = floor(UV * size_m / 0.035);
	vec2 m = (cell + 0.5) * 0.035 - size_m * 0.5;
	float len = length(m);
	float r = len / radius;
	if (r > 1.75 || reveal < 0.01) discard;
	float a0 = atan(m.y, m.x);
	// 两头一起绕着显出来，里面先有，外面后有
	float turn = fract(a0 / 3.1415927 + 0.25 + r * 0.22);
	if (turn + (vn(m * 5.0) - 0.5) * 0.25 > reveal * 1.30) discard;

	float c = cos(spin); float s = sin(spin);
	vec2 b = mat2(vec2(c, s), vec2(-s, c)) * m / radius;
	float a = atan(b.y, b.x);
	vec3 col = ink_color;
	bool on = false;
	float body = 0.86;
	if (r < body) {
		vec2 q = b / body;
		float d_up = length(q - vec2(0.0, 0.5));
		float d_dn = length(q + vec2(0.0, 0.5));
		bool dark = q.x < 0.0;
		if (d_up < 0.5) dark = true;
		if (d_dn < 0.5) dark = false;
		if (d_up < 0.16) dark = false;
		if (d_dn < 0.16) dark = true;
		// 笔触顺着转的方向拖
		float drag = ring_noise(a + r * 1.4, 2.6, len * 5.0);
		on = true;
		if (dark) {
			col = ink_color + vec3(0.10, 0.09, 0.15) * smoothstep(0.62, 0.90, drag);
		} else {
			float edge = smoothstep(0.55, 1.0, length(q));
			col = mix(yang_color * glow, vec3(0.50, 0.46, 0.86) * glow, edge * (0.50 + 0.6 * drag));
		}
	} else {
		// 外圈：一道淡白的细环，外面是顺着转向甩出去的墨
		float lash = ring_noise(a + (r - body) * 2.6, 3.4, 3.0 + (r - body) * 1.5);
		float fine = ring_noise(a + (r - body) * 2.6, 13.0, 9.0 + len * 1.6);
		float reach = 1.0 + splash * 0.72 * smoothstep(0.22, 0.72, lash);
		float dry = 0.18 + 0.56 * smoothstep(body, reach, r);
		if (r < reach && fine > dry) on = true;
		if (abs(r - 0.955) < 0.020) {
			on = fine > 0.24;
			col = vec3(0.80, 0.79, 0.90);
		}
	}
	if (!on) discard;
	// 散的时候一块块化开，从里往外
	if (dissolve > 0.0 && vn(b * 7.0 + 7.0) * 0.55 + h21(floor(cell / 2.0)) * 0.15 + r * 0.28 < dissolve * 1.12) discard;
	ALBEDO = col;
}
