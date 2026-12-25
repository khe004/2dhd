shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 震山铁掌：天上压下来的铁手，裂缝里的火自己发亮。几层叠起来就有厚度，下面几层只画黑边
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.10);
uniform float shade = 1.0;
uniform float energy = 1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < 0.5 || h21(floor(UV * vec2(textureSize(albedo_tex, 0)) / 4.0)) < dissolve) discard;
	float hot = smoothstep(0.25, 0.60, t.r - t.b);
	ALBEDO = t.rgb * 1.15 * shade + ember * hot * 1.6 * energy * shade;
}
