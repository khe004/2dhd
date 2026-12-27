shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, unshaded;

// 真武荡魔剑从天上落下来的那柄巨剑：玄铁剑身，金边和剑上的七星自己发亮，一道光从剑格往剑尖走。UV.y 从剑首 0 到剑尖 1
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_disable;
uniform vec3 gold : source_color = vec3(1.0, 0.74, 0.22);
uniform float energy = 1.0; // 落地那一下调高
uniform float dissolve : hint_range(0.0, 1.0) = 0.0; // 散的时候一块块缺掉；不用半透明，免得露出没虚化的背景

float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.53); return fract(p.x * p.y); }

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	vec2 cell = floor(UV * vec2(textureSize(albedo_tex, 0)) / 4.0);
	if (t.a < 0.5 || h21(cell) * 0.6 + (1.0 - UV.y) * 0.4 < dissolve) discard;
	float bright = smoothstep(0.10, 0.45, t.r - t.b * 0.6); // 金色的地方
	float sweep = 1.0 - smoothstep(0.0, 0.16, abs(UV.y - fract(TIME * 1.3) * 1.3));
	ALBEDO = t.rgb * vec3(1.02, 1.0, 0.74) + mix(t.rgb, gold, 0.75) * bright * (0.45 + sweep * 1.2) * energy + vec3(0.05, 0.05, 0.09) * sweep;
}
