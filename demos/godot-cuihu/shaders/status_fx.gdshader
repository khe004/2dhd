shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

// 状态效果（看板 #136）：脚下一圈加下半身一层，按人物的像素颗粒画。
// upright = 1 是立在身前的那层，0 是贴地的那层。

uniform int kind = 0; // 0 灼烧 1 中毒 2 寒霜 3 流血 4 太极
uniform float upright = 1.0;
uniform vec2 px = vec2(64.0, 48.0); // 这一层有多少个像素
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 41.27);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	if (upright > 0.5) {
		vec2 xz = vec2(INV_VIEW_MATRIX[2].x, INV_VIEW_MATRIX[2].z);
		vec3 fwd = (dot(xz, xz) > 1e-6) ? normalize(vec3(xz.x, 0.0, xz.y)) : vec3(0.0, 0.0, 1.0);
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
		vec4 at = MODEL_MATRIX[3];
		at.xyz += fwd * 0.12; // 站到人前面一点
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(fwd, 0.0), at);
	}
}

// 往上飘或往下掉的小点：分成几列，每列一颗，错开时间。返回 x 亮度、y 走到哪儿了
vec2 drops(vec2 p, float cols, float speed, float size) {
	float c = floor(p.x / px.x * cols);
	float r = hash(vec2(c, seed + 3.0));
	float t = fract(TIME * speed * (0.7 + 0.6 * r) + r * 7.0);
	vec2 at = vec2((c + 0.25 + 0.5 * hash(vec2(c, 9.0))) * px.x / cols, t * px.y);
	vec2 d = abs(p - at);
	return vec2(step(max(d.x, d.y), size), t);
}

void fragment() {
	vec2 p = floor(UV * px) + 0.5;
	vec2 q = p / px; // y 朝下
	float h = 1.0 - q.y; // 离地多高
	float side = abs(q.x - 0.5) * 2.0;
	vec3 col = vec3(1.0);
	float a = 0.0;
	float t = TIME + seed;
	if (upright > 0.5) {
		if (kind == 0) {
			float n = noise(vec2(p.x * 0.16 + seed, p.y * 0.13 + t * 5.0)) * 0.65 + noise(vec2(p.x * 0.34, p.y * 0.25 + t * 8.0)) * 0.35;
			float f = n * 1.25 - h * 1.25 - side * side * 0.55 - (1.0 - side) * 0.10 + 0.08;
			a = step(0.10, f) * 0.78;
			col = f > 0.46 ? vec3(1.0, 0.86, 0.42) : (f > 0.27 ? vec3(0.98, 0.55, 0.16) : vec3(0.78, 0.22, 0.09));
			vec2 s = drops(vec2(p.x, px.y - p.y), 7.0, 0.8, 0.8);
			if (s.x > 0.5 && a < 0.1) { a = (1.0 - s.y) * 0.9; col = vec3(1.0, 0.66, 0.24); }
		} else if (kind == 1) {
			vec2 b = drops(vec2(p.x, px.y - p.y), 6.0, 0.42, 2.0);
			vec2 b2 = drops(vec2(px.x - p.x, px.y - p.y), 9.0, 0.6, 1.0);
			a = max(b.x * (1.0 - b.y) * 0.85, b2.x * (1.0 - b2.y) * 0.8);
			col = b.x > 0.5 ? vec3(0.44, 0.78, 0.30) : vec3(0.68, 0.93, 0.44);
			float m = noise(vec2(p.x * 0.09 + t * 0.5, p.y * 0.12 + t * 0.7)) - h * 0.95 - side * side * 0.5;
			if (a < 0.2 && m > 0.02) { a = m > 0.22 ? 0.46 : 0.26; col = vec3(0.28, 0.58, 0.24); }
		} else if (kind == 2) {
			for (int i = 0; i < 7; i++) { // 几根冰棱，两边高中间矮，歪着长
				float k = float(i);
				float x0 = (0.08 + 0.14 * k + 0.05 * (hash(vec2(k, seed)) - 0.5)) * px.x;
				float out_ = abs(x0 / px.x - 0.5) * 2.0;
				float tall = (5.0 + 13.0 * hash(vec2(k, seed + 1.0))) * (0.35 + 0.75 * out_);
				float up = h * px.y;
				float dx = p.x - x0 - (x0 / px.x - 0.5) * up * 0.45;
				float w = 2.6 * (1.0 - up / tall);
				if (up < tall && abs(dx) < w) { a = 0.92; col = dx < 0.0 ? vec3(0.88, 0.97, 1.0) : vec3(0.42, 0.68, 0.90); }
			}
			float m = noise(vec2(p.x * 0.08 - t * 0.55, p.y * 0.16 + t * 0.2)) - h * 0.80 - side * side * 0.35;
			if (a < 0.1 && m > 0.10) { a = m > 0.30 ? 0.34 : 0.18; col = vec3(0.86, 0.94, 0.98); }
			vec2 s = drops(p, 6.0, 0.22, 0.8);
			if (s.x > 0.5) { a = 0.85 * smoothstep(0.0, 0.2, s.y); col = vec3(0.96, 0.99, 1.0); }
		} else if (kind == 3) {
			vec2 s = drops(vec2(p.x, p.y), 5.0, 0.85, 1.0);
			vec2 s2 = drops(vec2(p.x, p.y + 2.0), 5.0, 0.85, 1.0);
			a = max(s.x, s2.x) * 0.92 * step(side, 0.62);
			col = s.x > 0.5 ? vec3(0.80, 0.10, 0.08) : vec3(0.52, 0.04, 0.05);
		} else {
			vec2 s = drops(vec2(p.x, px.y - p.y), 5.0, 0.34, 0.8);
			a = s.x * (1.0 - s.y) * 0.85;
			col = vec3(0.84, 0.95, 0.99);
		}
	} else {
		vec2 c = (q - 0.5) * 2.0;
		float r = length(c);
		float ang = atan(c.y, c.x);
		if (kind == 0) {
			float n = noise(p * 0.18 + vec2(t * 0.8, -t * 0.6));
			float f = n + 0.35 - r;
			a = f > 0.0 ? 0.55 : 0.0;
			col = f > 0.32 ? vec3(0.95, 0.46, 0.13) : vec3(0.58, 0.16, 0.07);
		} else if (kind == 1) {
			float f = noise(p * 0.12 + vec2(t * 0.35, t * 0.2)) * 0.5 + 0.62 - r;
			a = f > 0.0 ? (f > 0.10 ? 0.50 : 0.72) : 0.0;
			col = f > 0.10 ? vec3(0.20, 0.42, 0.17) : vec3(0.50, 0.80, 0.32);
		} else if (kind == 2) {
			float f = noise(vec2(ang * 3.5, seed)) * 0.4 + 0.62 - r;
			float vein = abs(noise(p * 0.16 + seed) - 0.5);
			a = f > 0.0 ? 0.62 : 0.0;
			col = vein < 0.05 ? vec3(0.95, 0.99, 1.0) : vec3(0.62, 0.81, 0.92);
		} else if (kind == 3) {
			float f = noise(vec2(ang * 2.0, seed + 4.0)) * 0.45 + 0.30 - r;
			a = f > 0.0 ? 0.72 : 0.0;
			col = f > 0.12 ? vec3(0.42, 0.03, 0.04) : vec3(0.58, 0.07, 0.06);
		} else {
			float spin = fract((ang + t * 1.9) / TAU * 2.0); // 一前一后两股，追着转
			float band = abs(r - 0.78 + 0.16 * spin);
			a = step(band, 0.17 * (1.0 - spin)) * 0.88;
			col = fract((ang + t * 1.9) / TAU) < 0.5 ? vec3(0.90, 0.97, 1.0) : vec3(0.24, 0.52, 0.72);
		}
	}
	ALBEDO = pow(col, vec3(2.2)); // 上面写的是屏幕上看到的颜色
	ALPHA = a * strength;
	if (ALPHA < 0.02) {
		discard;
	}
}
