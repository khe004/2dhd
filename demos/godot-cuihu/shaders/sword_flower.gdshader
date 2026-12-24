shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 剑尖绽开的一朵剑花：五片尖瓣，bloom 从 0 开到 1
uniform vec3 core_color : source_color = vec3(1.0);
uniform vec3 mid_color : source_color = vec3(0.55, 0.92, 0.92);
uniform float bloom : hint_range(0.0, 1.0) = 0.0;
uniform float spin = 0.0;
uniform float alpha_scale : hint_range(0.0, 1.0) = 1.0;
uniform float px = 72.0;

void fragment() {
	if (alpha_scale <= 0.004 || bloom <= 0.01) discard;
	vec2 p = ((floor(UV * px) + 0.5) / px - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x) + spin;
	float seg = TAU / 5.0;
	float f = abs(mod(a, seg) / seg - 0.5) * 2.0; // 0 在瓣心，1 在两瓣之间
	float edge = mix(0.96, 0.22, pow(f, 0.75)) * bloom;
	float a2 = abs(mod(a + seg * 0.5, seg) / seg - 0.5) * 2.0;
	float inner = mix(0.56, 0.14, pow(a2, 0.8)) * bloom; // 里面一层短瓣，错开半瓣
	if (r > max(edge, inner)) discard;
	float vein = step(f, 0.10) * step(r, edge * 0.85);
	float rim = step(edge * 0.80, r);
	vec3 col = mix(mid_color, core_color * 1.5, max(max(vein, rim), step(r, inner)) * 0.9);
	ALBEDO = col;
	ALPHA = alpha_scale * (r < inner ? 1.0 : mix(0.55, 0.95, max(vein, rim)));
}
