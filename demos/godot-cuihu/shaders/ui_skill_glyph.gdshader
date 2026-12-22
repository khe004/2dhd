shader_type canvas_item;
// 战斗武学栏的招式图标：贴图是白色形状，这里染成招式自己的颜色，芯子提亮、外面一圈同色柔光。
// 柔光取自贴图的 mipmap，所以图标导入时要开 mipmap。
uniform vec4 tint : source_color = vec4(1.0);
uniform float glow = 0.9;
varying vec4 v_mod;

void vertex() {
	v_mod = COLOR; // fragment 里的 COLOR 已经乘过贴图，形状外是 0，用它会把柔光抹掉
}

void fragment() {
	float a = texture(TEXTURE, UV).a;
	float core = textureLod(TEXTURE, UV, 2.0).a;
	float halo = 0.0;
	for (int i = 0; i < 12; i++) {
		float ang = float(i) * TAU / 12.0;
		halo += textureLod(TEXTURE, UV + vec2(cos(ang), sin(ang)) * (i % 2 == 0 ? 0.05 : 0.025), 3.5).a;
	}
	halo = pow(max(halo / 12.0, 0.0001), 0.8) * glow;
	vec3 col = mix(tint.rgb, vec3(1.0), smoothstep(0.8, 1.0, core) * 0.38);
	COLOR = vec4(mix(tint.rgb, col, a), max(a, halo)) * v_mod;
}
