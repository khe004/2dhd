shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 虎爪手：三道撕开的爪痕，或者五根爪尖往中间扣紧。实色加深边，白天的石板地上也看得清
uniform vec3 tint : source_color = vec3(1.0, 0.52, 0.12);
uniform vec2 px_count = vec2(92.0, 92.0); // 贴片大小 / 0.0175
uniform bool grip = false;
uniform float flip = 1.0; // -1 就是从另一边撕下来
uniform float show : hint_range(0.0, 1.0) = 0.0; // 爪痕划到哪；爪尖扣紧多少
uniform float fade : hint_range(0.0, 1.0) = 0.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec2 cell = floor(UV * px_count);
	vec2 p = (cell + 0.5) / px_count * 2.0 - 1.0;
	if (show < 0.02) discard;
	float d = 9.0; // 离最近一道爪的中线多远，1 是边
	if (grip) {
		if (h21(floor(cell / 2.0)) < fade) discard;
		float r = length(p);
		float a = atan(p.y, p.x);
		float tip = mix(0.62, 0.30, show);
		float u = (r - tip) / 0.36; // 0 在爪尖，1 在爪根
		if (u < 0.0 || u > 1.0) discard;
		for (int i = 0; i < 5; i++) {
			float at = -1.5708 + float(i) * 1.2566 + u * u * 0.55;
			float da = abs(mod(a - at + 3.14159, 6.28318) - 3.14159) * r;
			d = min(d, da / (0.015 + 0.105 * sqrt(u) * (1.0 - 0.35 * u)));
		}
	} else {
		p.x *= flip;
		vec2 q = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80)) * p; // 斜着撕
		for (int i = 0; i < 3; i++) {
			float len = i == 1 ? 0.92 : 0.74;
			float y = q.y / len;
			float t = y * 0.5 + 0.5;
			if (abs(y) > 1.0 || t > show * 1.02 || t < fade * 1.05) continue;
			float x = q.x - (float(i) - 1.0) * 0.36 + 0.16 * y * y;
			d = min(d, abs(x) / (0.115 * (1.0 - y * y) * (0.55 + 0.45 * t)));
		}
	}
	if (d > 1.0) discard;
	ALBEDO = d < 0.22 ? vec3(1.0, 0.90, 0.62) : (d < 0.72 ? tint : tint * 0.16);
}
