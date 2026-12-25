shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 点穴手：身上亮起的一处穴位（亮芯、朱红圈、深边，外面一圈往外扩），或两处穴位之间的线。
// 用实色不用叠加，白天的石板地上也看得清
uniform vec3 tint : source_color = vec3(1.0, 0.24, 0.14);
uniform vec2 px_count = vec2(24.0, 24.0); // 贴片大小 / 0.0175
uniform bool is_line = false;
uniform float show : hint_range(0.0, 1.0) = 0.0; // 点：外圈扩到哪；线：画到哪
uniform float fade : hint_range(0.0, 1.0) = 0.0; // 散掉多少

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec2 cell = floor(UV * px_count);
	vec2 p = (cell + 0.5) / px_count;
	if (show < 0.02 || h21(cell) < fade) discard;
	if (is_line) {
		if (p.x > show) discard;
		ALBEDO = mix(tint * 0.45, tint * 1.5, step(abs(p.y - 0.5), 0.26));
	} else {
		float r = length(p * 2.0 - 1.0);
		float px = 2.0 / px_count.x;
		float ring = step(abs(r - show * 0.92), px * 0.9) * step(0.5, show) * step(show, 0.98);
		if (r > 0.46 && ring < 0.5) discard;
		vec3 c = r < 0.20 ? vec3(1.0, 0.95, 0.82) * 1.6 : (r < 0.36 ? tint * 1.6 : tint * 0.35);
		ALBEDO = r > 0.46 ? tint * 1.4 : c;
	}
}
