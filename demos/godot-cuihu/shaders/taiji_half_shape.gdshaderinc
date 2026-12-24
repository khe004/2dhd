// 半边太极（一条鱼）的形状，单位圆坐标，圆外为正
float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), u.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fish_sd(vec2 p) {
	float up = length(p - vec2(0.0, 0.5));
	float dn = length(p + vec2(0.0, 0.5));
	float d = max(max(length(p) - 1.0, p.x), 0.5 - up); // 左半圆挖掉上面的小圆
	d = min(d, dn - 0.5);        // 补上下面的小圆
	d = max(d, 0.16 - dn);       // 鱼眼是个洞
	return min(d, up - 0.16);    // 对面那颗眼
}
vec2 turn(vec2 p, float a) { float c = cos(a); float s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
