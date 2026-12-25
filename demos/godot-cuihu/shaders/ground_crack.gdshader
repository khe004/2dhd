shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 震山铁掌拍出来的坑：正中一个掌印，裂缝朝四面爬，缝里的火慢慢暗下去。一格两个场景像素（0.035 米）
uniform sampler2D hand_tex : source_color, filter_nearest, repeat_disable;
uniform float size_m = 6.0;
uniform vec2 hand_m = vec2(2.6, 4.2); // 掌印多大（米）
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.10);
uniform float show : hint_range(0.0, 1.0) = 0.0;
uniform float heat : hint_range(0.0, 1.0) = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;

float h11(float n) { return fract(sin(n * 91.7) * 4375.5); }
float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }
float hand(vec2 m) { // 掌印里外
	vec2 uv = m / hand_m + 0.5;
	return uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 ? 0.0 : step(0.5, texture(hand_tex, uv).a);
}

void fragment() {
	vec2 cell = floor(UV * size_m / 0.035);
	vec2 m = (cell + 0.5) * 0.035 - size_m * 0.5; // 米，正中是零
	if (show < 0.02 || h21(floor(cell / 2.0)) < fade) discard;
	float r = length(m) / (size_m * 0.5);
	float a = atan(m.y, m.x);
	float crack = 9.0;
	for (int i = 0; i < 11; i++) {
		float fi = float(i);
		float reach = (0.62 + 0.38 * h11(fi + 3.0)) * show;
		if (r > reach) continue;
		float seg = r * 7.0 + fi; // 一截一截拐
		float bend = mix(h11(floor(seg) + fi * 7.0), h11(floor(seg) + 1.0 + fi * 7.0), fract(seg)) - 0.5;
		float at = (fi + 0.5 * h11(fi)) * 0.5712 + bend * 0.34;
		float da = abs(mod(a - at + 3.14159, 6.28318) - 3.14159) * length(m);
		crack = min(crack, da / (0.26 * (1.0 - r / max(reach, 0.01)) + 0.018));
	}
	float in_hand = hand(m);
	float edge = in_hand * (1.0 - hand(m + vec2(0.07, 0.0)) * hand(m - vec2(0.07, 0.0)) * hand(m + vec2(0.0, 0.07)) * hand(m - vec2(0.0, 0.07)));
	if (in_hand < 0.5 && crack > 1.0) discard;
	vec3 dark = vec3(0.055, 0.045, 0.045);
	float hot = max(edge, in_hand < 0.5 ? step(crack, 0.40) : 0.0);
	ALBEDO = mix(dark * (0.8 + 0.6 * h21(cell)), ember * (0.5 + 1.4 * heat), hot * step(0.12, heat + 0.3 * h21(cell + 5.0) - 0.15));
	ALPHA = in_hand > 0.5 && edge < 0.5 ? 0.92 : 1.0;
}
