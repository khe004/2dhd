shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 掌影：贴图只管形状和掌纹，颜色由招式给；散的时候一块块缺掉
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 tint : source_color = vec3(0.90, 0.62, 0.66);
uniform float energy = 1.0;
uniform float dissolve : hint_range(0.0, 1.0) = 1.0;

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	if (t.a < 0.5 || h21(floor(UV * vec2(textureSize(albedo_tex, 0)) / 2.0)) < dissolve) discard;
	float line = smoothstep(0.55, 0.95, t.r); // 描边和掌心的漩涡
	ALBEDO = (tint * (0.35 + t.r * 0.75) + line * (vec3(1.0) - tint) * 0.75) * energy;
}
