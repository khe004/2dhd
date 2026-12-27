shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 龟蛇巨影：贴图黑底金线，从下往上显形，散的时候从边上碎掉
uniform sampler2D tex : source_color, filter_nearest, repeat_disable;
uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.24);
uniform float reveal : hint_range(0.0, 1.2) = 0.0;
uniform float energy = 1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec2 px_count = vec2(400.0, 300.0);

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec4 c = texture(tex, UV);
	if (c.a < 0.5) discard;
	vec2 cell = floor(UV * px_count / 4.0);
	float n = h21(cell);
	float line = (1.0 - UV.y) * 0.86 + n * 0.14; // 离地多高
	if (line > reveal || n < dissolve) discard;
	float lum = dot(c.rgb, vec3(0.4, 0.4, 0.2));
	float front = smoothstep(0.10, 0.0, reveal - line) * step(reveal, 1.05); // 显形的那条边发亮
	float pulse = 0.85 + 0.15 * sin(TIME * 5.0 + UV.y * 9.0);
	ALBEDO = mix(c.rgb * 0.7, gold * (0.45 + lum) * energy * pulse, smoothstep(0.16, 0.42, lum)) + gold * front * 1.3;
	ALPHA = 1.0;
}
