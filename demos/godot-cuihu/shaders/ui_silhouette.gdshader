shader_type canvas_item;
// 经脉页的人形剪影：贴图只用透明通道，本体压成墨色，边缘一圈淡金描边加青色柔光。
// 柔光从贴图的 mipmap 里取，所以剪影贴图导入时要开 mipmap；换剪影不用另做发光图。
uniform vec4 body_color : source_color = vec4(0.055, 0.063, 0.067, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.77, 0.55, 1.0);
uniform vec4 glow_color : source_color = vec4(0.56, 0.78, 0.79, 1.0);
uniform float glow_strength = 0.85;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	float rim = textureLod(TEXTURE, UV, 0.5).a * 2.0;
	float glow = textureLod(TEXTURE, UV, 3.0).a * 2.0;
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * TAU / 12.0;
		vec2 dir = vec2(cos(ang), sin(ang)) * (i % 2 == 0 ? 1.0 : 0.55);
		rim += textureLod(TEXTURE, UV + dir * 0.0028, 0.5).a;
		glow += textureLod(TEXTURE, UV + dir * 0.021, 3.0).a;
	}
	rim = smoothstep(0.02, 0.5, rim / 14.0);
	glow = pow(glow / 14.0, 1.2) * glow_strength;
	vec3 col = mix(glow_color.rgb, rim_color.rgb, rim);
	COLOR = vec4(mix(col, body_color.rgb, a), max(a, max(glow, rim * 0.75)));
}
